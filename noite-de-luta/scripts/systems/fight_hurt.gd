extends RefCounted
## O machucado dentro da luta jogada: liga o motor às feridas dos dois atletas (`fight_wounds.gd`). O golpe que entrou marca um
## lugar, o tempo faz sangrar e inchar, e daqui sai o que isso muda na luta: o soco que vem do lado do olho fechado, o ar que
## falta com o nariz quebrado, a luva que enxuga o sangue do olho e o rival que procura o corte.
##
## Só existe na luta jogada: `FightEngine.hurt` é nulo em toda luta simulada, que segue com a conta e o sorteio dela. O sorteio
## das feridas é delas e recomeça a cada round.

const Wounds := preload("res://scripts/systems/fight_wounds.gd")
const GLOVES := ["luva", "costas", "martelo", "palma"]
## Golpes que dão a volta na guarda: são os que somem quando o olho daquele lado fecha.
const ROUND := ["arco", "cai", "chute", "cotovelo"]

## O que a vista curta tira: pontos de defesa, e chance de acerto a favor de quem vem pelo lado cego ou contra quem bate sem
## enxergar direito.
const DIM := 12.0
const SIDE := 0.11
const WILD := 0.08
## Quanto do fôlego o nariz entupido segura.
const CHOKE := 0.24

## Passar a luva no olho: quanto sangue pede o gesto, quanto ele dura e o descanso até o próximo.
const WET := 0.42
const WIPE_S := 0.60
const AGAIN_S := 9.0
## Distância em que ninguém alcança ninguém. Mais perto que isso só quem não pensa limpa o rosto.
const SAFE := -0.62

var skin: Array[Wounds] = []
## O membro do golpe que está sendo resolvido: 1 é o direito, -1 o esquerdo.
var arm := 0
## O que o último golpe na cabeça fez (`Wounds.strike`).
var landed := {}
## O lado do corpo ou da perna que o último golpe embaixo marcou.
var side := 0
## Segundos que faltam do gesto de limpar o olho.
var wiping := [0.0, 0.0]
var _eye := [0, 0]
var _still := [0.0, 0.0]
var _rest := [0.0, 0.0]
## A mão que bateu por último no chão. A primeira é sempre a de trás.
var _mat := [0, 0]
var _said: Array[Dictionary] = [{}, {}]
var _page := [[], []]
var _page_at := [-99.0, -99.0]
var _page_news := [-1, -1]


## `pair` traz as feridas que já existem (o boxe guarda as dele de um round para o outro).
func _init(e: FightEngine, pair: Array = []) -> void:
	for i in 2:
		if pair.size() == 2:
			skin.append(pair[i])
			continue
		var w := Wounds.new("boxe" if e.boxe != null else "mma", hash([e._judge_seed, i, "pele"]), float(e.rules.get("gloves", 0.0)))
		w.skin_of(e.f[i].id, e.f[i].wear / 12.0)
		if float(e.s[i].head) > 0.0 or float(e.s[i].cut) > 0.0:
			# Pegou o controle no meio da luta: o rosto já vem marcado.
			w.adopt(e.s[i], i)
		skin.append(w)


## Cada round recomeça o sorteio das feridas daqui.
func bell(e: FightEngine) -> void:
	for i in 2:
		skin[i].reseed(hash([e._judge_seed, e.round_no, i, "ferida"]))
		_page_at[i] = -99.0
	_mat = [0, 0]
	wiping = [0.0, 0.0]
	_still = [0.0, 0.0]
	_rest = [0.0, 0.0]


# --- O golpe ------------------------------------------------------------------------------

## O membro que bate, do ponto de vista de quem bate. O mapa do controle diz quais golpes saem da frente, e estes saem de lá
## sem estar no mapa (`FightStage2D.CONTACT` é quem desenha; a prova confere um por um).
const LEAD := ["cotovelada", "cotovelada_subida", "cotovelada_corte", "soco_cintura"]


static func limb(e: FightEngine, i: int, kind: String) -> int:
	var rear := 1 if e._stance(i) == 0 else -1
	return -rear if kind in PadMoves.FRONT or kind in LEAD else rear


func swing(e: FightEngine, i: int, kind: String) -> void:
	landed = {}
	side = 0
	arm = limb(e, i, kind)
	if e.pos != "chao":
		_mat = [0, 0]


## Por cima no chão as mãos se revezam. O joelho não muda a vez delas.
func pound(e: FightEngine, i: int, kind: String) -> void:
	landed = {}
	side = 0
	var rear := 1 if e._stance(i) == 0 else -1
	arm = rear if int(_mat[i]) == 0 else -int(_mat[i])
	if kind != "joelhada":
		_mat[i] = arm


func head(e: FightEngine, att: int, kind: String, dmg: float, quality: float, ground: bool) -> void:
	var d := 1 - att
	var wet := skin[d].wetness()
	landed = skin[d].strike(kind, dmg, quality, float(arm), ground, _aims(e, att))
	if Wounds.tool_of(kind) in GLOVES:
		skin[att].bloody_glove(float(arm), wet, float(landed.e))
	write(e, d)


## Choque de cabeças: abre um corte fundo ou raso sem perguntar à sorte das feridas.
func clash(e: FightEngine, i: int, deep: float) -> void:
	landed = skin[i].strike("cabecada", 0.62, 0.8, 0.0, false, 0.0, deep)
	write(e, i)
	if landed.opened:
		e._log(i, "forte", "O choque abre um corte %s de %s." % [_where(i), e.f[i].short_name()])
	landed = {}


## Corpo e pernas: a canela da frente de quem levou, a costela do lado da mão.
func low(e: FightEngine, att: int, zone: String, kind: String, dmg: float, quality: float) -> void:
	var d := 1 - att
	side = skin[d].bruise_body(zone, kind, dmg, quality, float(arm), 1.0 if e._stance(d) == 1 else -1.0)


func guard(att: int, kind: String, power: float) -> void:
	skin[1 - att].guarded(kind, power, float(arm))


## Com que vontade ele procura o corte do outro. Quem joga acerta quando escolhe a mão daquele lado.
func _aims(e: FightEngine, att: int) -> float:
	if att == e.control_side:
		return 0.34
	var focus := 0.14 if int(e.plans[att].alvo) == 1 else 0.0
	return clampf(0.05 + 0.30 * e._savvy(att) + focus, 0.0, 0.50)


## Os campos que a tela, o canto, o médico e a fita sempre leram.
func write(e: FightEngine, i: int) -> void:
	var st: Dictionary = e.s[i]
	skin[i].fill(st)
	st.trend[-1] = maxi(st.trend[-1], FightDamage.index_of(st.bleed))


## O lance leva o lado, o ponto e o sangue que saltou.
func mark(type: String, data: Dictionary) -> void:
	if type == "gnp":
		data["hand"] = arm
	if type not in ["golpe", "gnp"] or not bool(data.get("hit", false)):
		return
	if landed.is_empty():
		if side != 0:
			data["flank"] = side
		return
	data["flank"] = int(landed.flank)
	data["spot"] = [snappedf(landed.spot.x, 0.01), snappedf(landed.spot.y, 0.01)]
	data["contact_site"] = Wounds.OLD[landed.part]
	if float(landed.burst) > 0.0:
		data["burst"] = snappedf(landed.burst, 0.01)


## O que a transmissão vê depois do golpe. O nariz quebrado também é lesão: tira o ar até o fim.
func tell(e: FightEngine, att: int) -> void:
	if landed.is_empty():
		return
	var d := 1 - att
	var a := e.f[att].short_name()
	var b := e.f[d].short_name()
	var w := skin[d]
	if landed.opened:
		var deep := w.cut_now[landed.cut].x
		e._log(att, "forte", ("%s abre um corte fundo %s de %s. O sangue desce na hora." if deep > 0.5 else "%s abre um corte %s de %s.") % [a, _where(d), b])
	elif landed.again:
		e._log(att, "forte", "O golpe reabre o corte de %s." % b)
	elif landed.nose == "sangra":
		e._log(att, "info", "O nariz de %s começa a sangrar." % b)
	elif landed.lip and not _said[d].has("labio"):
		_said[d]["labio"] = true
		e._log(att, "info", "%s está com a boca sangrando." % b)
	if landed.nose == "quebra":
		e.incidents.hurt(e, d, "nariz", 0.0)


func _where(d: int) -> String:
	return Wounds.place_name(landed.part, landed.flank, landed.part == Wounds.BROW and skin[d].cut_at[landed.cut].y < 0.27)


# --- O tempo ------------------------------------------------------------------------------

func live(e: FightEngine, i: int, dt: float) -> void:
	var w := skin[i]
	# De bruços ou com as costas tomadas o sangue cai para a frente, não para a garganta.
	var flat: bool = e.pos == "chao" and i != e.top and e.gpos != "costas"
	w.step(dt, 0.30 + 0.70 * float(e.s[i].effort), flat)
	if e.pos != "solto":
		w.rub(skin[1 - i], dt, e.pos == "chao")
	w.fill(e.s[i])
	_wipe(e, i, dt)
	_watch(e, i)


## O olho que fecha e o sangue que entra nele: a narração fala uma vez de cada um.
func _watch(e: FightEngine, i: int) -> void:
	var w := skin[i]
	var told := _said[i]
	for eye in 2:
		var lid: float = w.lids[eye]
		var which := "direito" if eye == Wounds.RIGHT else "esquerdo"
		if lid > 0.92 and not told.has("fechou%d" % eye):
			told["fechou%d" % eye] = true
			told["fecha%d" % eye] = true
			e._log(i, "forte", "O olho %s de %s fechou." % [which, e.f[i].short_name()])
		elif lid > 0.45 and not told.has("fecha%d" % eye):
			told["fecha%d" % eye] = true
			e._log(i, "info", "O olho %s de %s está fechando." % [which, e.f[i].short_name()])
		if float(w.eyes[eye]) > 0.55 and int(told.get("sangue%d" % eye, 0)) != e.round_no:
			told["sangue%d" % eye] = e.round_no
			e._log(i, "info", "O sangue está entrando no olho %s de %s." % [which, e.f[i].short_name()])


## Longe do outro, ele passa a luva no olho e volta a enxergar. Meio segundo com a guarda aberta: quem chega nessa hora acerta.
func _wipe(e: FightEngine, i: int, dt: float) -> void:
	_rest[i] = maxf(0.0, float(_rest[i]) - dt)
	if float(wiping[i]) > 0.0:
		var before := float(wiping[i])
		wiping[i] = maxf(0.0, before - dt)
		if before > WIPE_S * 0.4 and float(wiping[i]) <= WIPE_S * 0.4:
			skin[i].wipe(int(_eye[i]))
		return
	var wet := skin[i].wettest()
	if wet.y < WET or float(_rest[i]) > 0.0 or not _clear(e, i):
		_still[i] = 0.0
		return
	_still[i] = float(_still[i]) + dt
	if float(_still[i]) < (0.55 if i == e.control_side else 0.80):
		return
	_still[i] = 0.0
	_rest[i] = AGAIN_S
	_eye[i] = int(wet.x)
	wiping[i] = WIPE_S
	e._beat("limpa", i, {"eye": 1 if int(wet.x) == Wounds.RIGHT else -1})


## Dá para tirar a mão da guarda agora? Quem joga só limpa quando não está pedindo nada com as mãos.
func _clear(e: FightEngine, i: int) -> bool:
	if e.pos != "solto" or e._pilot == null or float(e.s[i].rock) > 0.2 or not e._pilot.at_ease():
		return false
	if i == e.control_side:
		return e.direct_range < SAFE and e.direct_guard.is_empty() and e._pilot._queued.is_empty()
	return e.direct_range < lerpf(SAFE + 0.5, SAFE, e._savvy(i))


# --- O canto ------------------------------------------------------------------------------

## O minuto no banco. A equipe sempre encosta no rosto; quando o canto escolhe cuidar dele, `treat` faz o serviço inteiro.
func minute(e: FightEngine, i: int) -> void:
	skin[i].rest(60.0)
	skin[i].treat(0.35, 0.55)
	skin[i].fill(e.s[i])


func treat(e: FightEngine, i: int, skill: float) -> void:
	skin[i].treat(skill)
	skin[i].fill(e.s[i])


## O jogo parou para o médico olhar: a toalha passa e a gaze segura o pior corte por um tempo.
func hold(e: FightEngine, i: int) -> void:
	var w := skin[i]
	w.towel()
	for n in Wounds.CUTS:
		if w.has_cut(n):
			w.press(n, 0.45)
	w.fill(e.s[i])


## Mandaram seguir com o corte fundo: ele abre mais na primeira troca.
func worsen(e: FightEngine, i: int) -> void:
	skin[i].deepen(0.22)
	skin[i].fill(e.s[i])


# --- O que isso muda ----------------------------------------------------------------------

## Pontos de defesa que a vista curta tira.
func dim(i: int) -> float:
	return DIM * skin[i].haze() + 1.1 * skin[i].wetness()


## Parte do fôlego que o nariz entupido segura.
func choke(i: int) -> float:
	return CHOKE * skin[i].stuffy()


## O golpe pelo lado do olho fechado não é visto, e quem enxerga mal erra a distância.
func odds(e: FightEngine, att: int, kind: String, zone: String) -> float:
	var out := -WILD * skin[att].haze()
	if zone == "head":
		var d := 1 - att
		out += SIDE * skin[d].blind(Wounds.flank_of(kind, float(limb(e, att, kind))), Wounds.family_of(kind) in ROUND)
		if float(wiping[d]) > 0.0:
			out += 0.16
	return out


## O quanto vale bater em cada lado do rosto dele, direito e esquerdo: o olho que não vê e o corte que sangra.
func lures(d: int) -> Vector2:
	var w := skin[d]
	var out := Vector2(1.0 - w.seeing.x, 1.0 - w.seeing.y) * 0.9
	for n in Wounds.CUTS:
		if w.has_cut(n):
			var worth := 0.45 * w.cut_now[n].x + 0.35 * w.cut_now[n].z
			if w.cut_at[n].x >= 0.0:
				out.x = maxf(out.x, worth)
			else:
				out.y = maxf(out.y, worth)
	return out


## O rival escolhe a mão que chega por ali, na medida do que ele entende de luta.
func pull(e: FightEngine, att: int, kind: String, lure: Vector2) -> float:
	if lure == Vector2.ZERO:
		return 1.0
	var way := Wounds.flank_of(kind, float(limb(e, att, kind)))
	return 1.0 + 1.5 * e._savvy(att) * (lure.x if way > 0.0 else lure.y)


# --- Quem lê ------------------------------------------------------------------------------

## O rosto dos dois para a tela. Entre um acontecimento e outro a tela anda sozinha com o mesmo `step`, então a mesma folha
## serve a vários lances.
func pages(now: float) -> Array:
	for i in 2:
		if int(_page_news[i]) != skin[i].news or now - float(_page_at[i]) > 4.0 or now < float(_page_at[i]):
			_page[i] = skin[i].sheet()
			_page_at[i] = now
			_page_news[i] = skin[i].news
	return [_page[0], _page[1]]
