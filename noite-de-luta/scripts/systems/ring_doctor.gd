extends RefCounted
## O médico da luta jogada (4.63), no MMA e no boxe. Ele responde às três perguntas de um médico de ringue: o corte está num
## lugar perigoso e dá para segurar o sangue? Ele enxerga? A cabeça dele está boa? Quase todo corte segue: o que para a luta é
## o lugar e a profundidade, o sangue que não sai do olho, o olho que fechou e quem não acompanha a luz.
##
## A decisão sai do que se vê no rosto, sem sorteio. Na dúvida sobre a vista ou a cabeça ele acende a lanterna e o atleta tem de
## seguir a luz (`Light`), na mão de quem joga. A luta simulada continua com a conta dela em `fight_engine.gd`.
##
## Base: manual médico da AIBA (o corte de sobrancelha só para quando está sobre um nervo, na pálpebra ou cega o olho), regras
## unificadas do MMA (o relógio para durante o round só por causa de um corte) e o teste do H para os movimentos dos olhos.

enum { GO, WATCH, STOP }

const SITES := 4
## Profundidade em que aparece o osso, na medida de cada esporte.
const BONE := {"mma": 0.95, "boxe": 0.62}
## Supercílio, maçã, nariz e boca: quanto um corte do mesmo tamanho preocupa em cada lugar.
const PLACE: Array[float] = [1.0, 0.80, 0.74, 0.62]
## Inchaço em que o olho começa a fechar e em que fecha de vez, já com o gelo do intervalo.
const LID := {"mma": Vector2(0.60, 1.24), "boxe": Vector2(0.44, 1.04)}
## Daqui ele quer ver de perto; daqui ele avisa; daqui ele para. Quem já foi avisado tem menos folga. No MMA quase toda luta
## tem sangue: ele só entra pelo que preocupa.
const SEE := {"mma": 0.59, "boxe": 0.50}
const WARN := 0.72
const LIMIT := 1.0
const WARNED := 0.91
## Só volta a olhar se piorou.
const WORSE := 0.08
## O que a lanterna muda, para mais e para menos.
const LAMP := 0.36
const FAIR := 0.56

const TEXT := {
	"raso": ["Corte raso no supercílio.", "Corte raso na maçã do rosto.", "O nariz está sangrando.", "O lábio abriu por dentro."],
	"fundo": ["Corte fundo no supercílio, longe do olho.", "Corte fundo embaixo do olho.", "O nariz não estanca.", "O corte pega a borda do lábio."],
	"osso": ["Dá para ver o osso da sobrancelha.", "O corte abriu até o osso do rosto.", "Esse nariz está quebrado.", "O corte atravessa o lábio."],
	"palpebra": "O corte está descendo para a pálpebra.",
	"nervo": ["O corte está em cima do nervo da testa.", "O corte está em cima do nervo do rosto."],
	"sangue": "O sangue está caindo dentro do olho.",
	"olho": "O olho está fechando.",
	"fechado": "O olho fechou.",
	"cabeca": "Ele caiu no round. Quero ver os olhos dele.",
	"tonto": "Ele ainda está tonto.",
}
const ANSWER := {
	GO: {"corte": "Está controlado. Pode seguir.", "olho": "Ele enxerga. Pode seguir.", "cabeca": "Os olhos estão bons. Pode seguir."},
	WATCH: {"corte": "Mais um round. Se abrir, eu paro.", "olho": "Mais um round. Se fechar, eu paro.", "cabeca": "Estou de olho nele. Mais uma queda e eu paro."},
	STOP: {"corte": "Com esse corte não dá para continuar.", "olho": "Ele não enxerga desse lado. Acabou.", "cabeca": "Ele não acompanha a luz. Acabou."},
}
## O que vai para o cartão e para a narração.
const WHY := {"corte": "interrupção médica (corte)", "olho": "interrupção médica (olho fechado)", "cabeca": "interrupção médica (atordoado)"}


## A tela vai mostrar o exame? Sem ela (prova, robô, resto simulado) a resposta sai na hora.
var hands_on := false
## O exame aberto no meio do round, com o relógio parado: {side, kind, risk, text, lamp...}.
var call := {}
## Quem ele quer ver antes do próximo round, e o que viu: {} para ninguém.
var due: Array[Dictionary] = [{}, {}]
## Cada exame da noite, para a tela e para o resumo: {round, side, live, kind, answer}.
var notes: Array[Dictionary] = []
var sport := "mma"
var _seed := 0
var _seen: Array[float] = [0.0, 0.0]
var _told: Array[bool] = [false, false]
## Como cada um chegou ao gongo: quedas do round e o quanto ainda estava balançado.
var _bell := [Vector2.ZERO, Vector2.ZERO]
var _wet: Array[float] = [0.0, 0.0]
var _opened: Array[float] = [0.0, 0.0]
var _stopped_at := -1


func setup(which: String, number: int) -> void:
	sport = which
	_seed = number


# --- O que ele vê -------------------------------------------------------------------------

## O rosto em números de 0 a 1 (1 = não dá mais). `blows`: pancada acumulada na cabeça, também de 0 a 1.
static func chart(which: String, sites: Array, flows: Array, swell: float, marks: Array, blows: float, bell := Vector2.ZERO) -> Dictionary:
	var deep: Array[float] = []
	var wet: Array[float] = []
	for i in SITES:
		deep.append(maxf(0.0, float(sites[i])) / float(BONE[which]))
		wet.append(clampf(float(flows[i]), 0.0, 1.0))
	var lid: Vector2 = LID[which]
	return {"deep": deep, "wet": wet, "shut": clampf((swell - lid.x) / (lid.y - lid.x), 0.0, 1.4),
		# De que lado do olho está o inchaço, para a lanterna sumir atrás da pálpebra.
		"orbit": clampf(float(marks[0]) + 0.7 * float(marks[1]), 0.0, 1.0),
		"blows": clampf(blows, 0.0, 1.0), "downs": bell.x, "rocked": clampf(bell.y, 0.0, 1.0)}


## O atleta do motor, com o cuidado que o canto já deu.
static func athlete(e: FightEngine, i: int, bell := Vector2.ZERO) -> Dictionary:
	var s: Dictionary = e.s[i]
	var which := "boxe" if e.boxe != null else "mma"
	var total := 0.0
	for v: float in s.sites:
		total += v
	# O curativo do canto fecha parte do corte sem apagar o lugar dele.
	var held := lerpf(1.0, clampf(float(s.cut) / total, 0.3, 1.0), 0.6) if total > 0.01 else 1.0
	var sites: Array = s.sites.map(func(v: float) -> float: return v * held)
	var c := chart(which, sites, s.flows, float(s.swell) + float(s.edema) * 0.5, s.marks, float(s.head) / 2.8, bell)
	return skin(c, e.hurt.skin[i]) if e.hurt != null else c


## O boxeador do circuito como ele volta do banco (`BoxingMatch.Boxer.mended`).
static func boxer(face: Dictionary, bell := Vector2.ZERO) -> Dictionary:
	var c := chart("boxe", face.sites, face.flows, face.swell, face.marked, face.head, bell)
	return skin(c, face.wounds) if face.has("wounds") else c


## Na luta jogada ele olha a ferida de verdade (`fight_wounds.gd`): onde ela está, quanto sangue já entrou no olho e qual
## dos dois olhos está fechando (1 a direita do atleta, -1 a esquerda).
static func skin(c: Dictionary, wounds: RefCounted) -> Dictionary:
	c["spots"] = wounds.spots()
	c.wet[0] = maxf(c.wet[0], wounds.wettest().y)
	c["eye"] = 1 if wounds.lids.x >= wounds.lids.y else -1
	return c


## Onde o corte foi abrir quando só se tem os números: longe de tudo, descendo para a pálpebra ou em cima de um nervo. Igual a
## luta inteira.
func spot(i: int, site: int) -> String:
	var roll := absi(hash([_seed, i, site, "lugar"])) % 100
	match site:
		0: return "palpebra" if roll < 22 else ("nervo" if roll < 40 else "")
		1: return "nervo" if roll < 24 else ""
	return ""


## O pior achado. `lamp` diz se a dúvida é de vista ou de cabeça, que só a luz resolve.
func find(i: int, c: Dictionary) -> Dictionary:
	var best := {"side": i, "kind": "corte", "site": -1, "risk": 0.0, "text": "", "lamp": false, "chart": c}
	for site in SITES:
		var deep := float(c.deep[site])
		if deep <= 0.02:
			continue
		var at: String = c.spots[site] if c.has("spots") else spot(i, site)
		var risk := deep * PLACE[site] * (1.16 if at == "palpebra" else (1.10 if at == "nervo" else 0.92))
		# Sangue que o canto não segurou pesa mais perto do olho.
		risk += float(c.wet[site]) * (0.34 if site == 0 else 0.18) * minf(1.0, deep * 1.6)
		if risk <= float(best.risk):
			continue
		best.risk = risk
		best.site = site
		best.kind = "corte"
		if site == 0 and float(c.wet[0]) > 0.42:
			best.text = TEXT.sangue
		elif deep >= 0.92:
			best.text = TEXT.osso[site]
		elif at == "palpebra" and deep > 0.35:
			best.text = TEXT.palpebra
		elif at == "nervo" and deep > 0.35:
			best.text = TEXT.nervo[site]
		else:
			best.text = TEXT.fundo[site] if deep > 0.50 else TEXT.raso[site]
	var shut := float(c.shut)
	if shut > float(best.risk):
		best.merge({"risk": shut, "site": 0, "kind": "olho", "text": TEXT.fechado if shut > 0.92 else TEXT.olho}, true)
	var head := minf(0.66, 0.34 * float(c.downs)) + 0.34 * float(c.rocked) + 0.24 * smoothstep(0.55, 1.0, float(c.blows))
	if head > float(best.risk) and float(c.downs) > 0.0:
		best.merge({"risk": head, "site": -1, "kind": "cabeca", "text": TEXT.tonto if float(c.rocked) > 0.4 else TEXT.cabeca}, true)
	best.lamp = best.kind != "corte" or float(c.wet[0]) > 0.42
	return best


## Vale a pena subir no ringue? O aviso dado antes faz ele voltar; o mesmo machucado de sempre, não.
func wants(f: Dictionary) -> bool:
	var i: int = f.side
	return float(f.risk) >= float(SEE[sport]) and (float(f.risk) >= _seen[i] + WORSE or _told[i] and float(f.risk) >= WARN)


# --- A resposta ---------------------------------------------------------------------------

## `score`: como ele seguiu a luz, de 0 a 1. Sem lanterna o número não pesa.
func judge(f: Dictionary, score: float) -> Dictionary:
	var i: int = f.side
	var risk := float(f.risk)
	if f.lamp:
		risk += (FAIR - clampf(score, 0.0, 1.0)) * LAMP
	# Cada médico tem a sua régua, a mesma para os dois cantos.
	risk += (absi(hash([_seed, "medico"])) % 100 / 100.0 - 0.5) * 0.08
	var answer := STOP if risk >= (WARNED if _told[i] else LIMIT) else (WATCH if risk >= WARN else GO)
	return {"side": i, "kind": f.kind, "answer": answer, "risk": risk, "text": ANSWER[answer][f.kind], "why": WHY[f.kind]}


## Guarda o que foi dito: da próxima vez ele compara.
func keep(f: Dictionary, a: Dictionary, round_no: int, live: bool) -> void:
	var i: int = f.side
	_seen[i] = maxf(_seen[i], float(f.risk))
	_told[i] = _told[i] or a.answer == WATCH
	notes.append({"round": round_no, "side": i, "live": live, "kind": f.kind, "answer": a.answer, "text": f.text, "said": a.text})


func told(i: int) -> bool:
	return _told[i]


## Quem não está na mão de ninguém segue a luz como o estado dele deixa.
static func reads(c: Dictionary, luck: float) -> float:
	return clampf(0.94 - 0.60 * daze(c) - 0.34 * smoothstep(0.35, 1.0, float(c.shut)) + 0.10 * luck, 0.0, 1.0)


## O quanto a pancada mexe com os olhos dele agora.
static func daze(c: Dictionary) -> float:
	return clampf(0.30 * float(c.downs) + 0.55 * float(c.rocked) + 0.35 * smoothstep(0.45, 1.0, float(c.blows)), 0.0, 1.0)


# --- Luta jogada no motor -----------------------------------------------------------------

## O gongo: o que ele leva para o intervalo, antes de o canto trabalhar.
func bell(e: FightEngine) -> void:
	for i in 2:
		var rows: Array = e.boxe.stats if e.boxe != null else (e.round_stats.back() if not e.round_stats.is_empty() else [])
		var downs := float(rows[1 - i].kd) if rows.size() == 2 else 0.0
		_bell[i] = Vector2(downs, maxf(float(e.s[i].rock), float(e.s[i].shock) * 0.5))
		_wet[i] = 0.0
	_stopped_at = -1


func bell_of(i: int) -> Vector2:
	return _bell[i]


## Depois do canto: quem ele quer ver antes do próximo round. Devolve se alguém vai ser examinado.
func rounds(e: FightEngine) -> bool:
	var any := false
	for i in 2:
		var f := find(i, athlete(e, i, _bell[i]))
		due[i] = f if wants(f) else {}
		any = any or not due[i].is_empty()
	return any


## Corte que se abre e joga sangue no olho durante o round: na primeira pausa da troca o árbitro para o relógio e chama o médico.
## Uma vez por round, longe do gongo e nunca para salvar quem está balançado.
func patrol(e: FightEngine, dt: float) -> void:
	if not call.is_empty() or e.finished or e.boxe != null and e.boxe.counting():
		return
	for i in 2:
		var s: Dictionary = e.s[i]
		var eye: float = 1.20 * e.hurt.skin[i].wettest().y if e.hurt != null else float(s.flows[0]) * 1.15 + float(s.flows[1]) * 0.25
		_wet[i] = _wet[i] + dt if eye > 0.52 else maxf(0.0, _wet[i] - dt * 2.0)
		if _stopped_at == e.round_no or _wet[i] < 5.0 or e.round_s - e.t < 25.0 or e.pos != "solto":
			continue
		if maxf(float(e.s[0].rock), float(e.s[1].rock)) > 0.22 or not e._pilot.at_ease() or float(s.sites[0]) < _opened[i] + 0.10:
			continue
		var f := find(i, athlete(e, i))
		if f.kind != "corte" or float(f.risk) < float(SEE[sport]):
			continue
		_stopped_at = e.round_no
		_opened[i] = float(s.sites[0])
		_wet[i] = 0.0
		f.live = true
		call = f
		return


# --- A luz --------------------------------------------------------------------------------

## O teste do H encurtado: a lanterna vai a um lado, sobe ou desce na ponta, atravessa para o outro e volta. Quem está inteiro
## acompanha; a pancada atrasa o olhar, faz ele fugir e tremer na ponta, e a pálpebra inchada esconde a luz de um lado.
class Light extends RefCounted:
	const SPAN := 5.4
	## A luz parada no meio, para achar onde ela está.
	const GRACE := 0.50
	## Folga para contar que ele está olhando. Uma reação humana comum cabe nela no trecho mais rápido.
	const NEAR := 0.44
	const PATH: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0.50, 0, 0), Vector3(1.50, 1, 0), Vector3(2.15, 1, 0.8),
		Vector3(3.70, -1, 0), Vector3(4.35, -1, -0.8), Vector3(5.40, 0, 0)]
	var t := 0.0
	var at := Vector2.ZERO
	var gaze := Vector2.ZERO
	var daze := 0.0
	## O quanto o olho fechou e de que lado, na vista do próprio atleta: 1 é o direito dele, à direita da tela.
	var lid := 0.0
	var lid_side := 0.0
	var _way := Vector2.ONE
	var _good := 0.0
	var _all := 0.0
	var _wander := 0.0

	func setup(c: Dictionary, side: float, number: int) -> void:
		var script: GDScript = load("res://scripts/systems/ring_doctor.gd")
		daze = script.daze(c)
		lid = smoothstep(0.25, 1.1, float(c.shut))
		lid_side = side
		_way = Vector2(1.0 if number % 2 == 0 else -1.0, 1.0 if number % 4 < 2 else -1.0)
		_wander = float(absi(number) % 628) / 100.0

	## Onde a lanterna está agora. X para a direita de quem olha, Y para cima.
	func lamp(now: float) -> Vector2:
		for k in range(1, PATH.size()):
			if now <= PATH[k].x:
				var w := smoothstep(0.0, 1.0, (now - PATH[k - 1].x) / (PATH[k].x - PATH[k - 1].x))
				var q := PATH[k - 1].lerp(PATH[k], w)
				return Vector2(q.y, q.z) * _way
		return Vector2.ZERO

	## `want` é para onde quem joga aponta os olhos, de -1 a 1.
	func step(dt: float, want: Vector2) -> void:
		t += dt
		at = lamp(t)
		var goal := want.limit_length(1.5)
		# O olhar foge devagar e, na ponta, treme de volta para o meio.
		goal += Vector2(sin(t * 1.7 + _wander), cos(t * 2.3 + _wander * 1.7)) * 0.20 * daze
		if absf(gaze.x) > 0.72:
			goal.x -= signf(gaze.x) * 0.30 * daze * maxf(0.0, sin(t * 21.0))
		gaze = gaze.lerp(goal, 1.0 - exp(-dt / (0.035 + 0.11 * daze)))
		if t < GRACE:
			return
		_all += dt
		if on():
			_good += dt

	func on() -> bool:
		return gaze.distance_to(at) < NEAR

	func over() -> bool:
		return t >= SPAN

	func score() -> float:
		return smoothstep(0.18, 0.86, _good / _all) if _all > 0.0 else 0.0

	func share() -> float:
		return _good / (SPAN - GRACE)

	## Quanto da luz o inchaço esconde agora.
	func hidden() -> float:
		return lid * smoothstep(0.15, 0.85, at.x * lid_side + 0.25 * at.y)
