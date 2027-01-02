extends RefCounted
## Dois corpos de carne e osso não ocupam o mesmo lugar. As fichas do chão dizem aonde cada mão e cada pé
## quer ir; aqui o que entrou no outro atleta sai pela superfície: pé e canela, mão e braço, tronco,
## pescoço e cabeça. Cada parte é uma cápsula com a grossura medida na malha. Os ossos guardam o
## comprimento e o desvio passa de um quadro para o outro, para ninguém saltar.

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
## Pontos que só existem aqui: os dois lados do tronco embaixo, no meio e em cima, o rosto e a nuca, o miolo do peito e a ponta das mãos e dos pés.
const LOW := 17
const HIGH := 19
const SKULL := 21
const TIP := 22
const TOE := 24
const WAIST := 26
const CORE := 28
const NAPE := 29
const CALF := 30
const COUNT := 32
const PARTS := 20
const CAPS: Array[Vector2i] = [Vector2i(LOW, WAIST), Vector2i(LOW + 1, WAIST + 1), Vector2i(NECK, HEAD), Vector2i(SKULL, NAPE),
	Vector2i(HP, KN), Vector2i(HP + 1, KN + 1), Vector2i(CALF, AN), Vector2i(CALF + 1, AN + 1), Vector2i(AN, TOE), Vector2i(AN + 1, TOE + 1),
	Vector2i(SH, EL), Vector2i(SH + 1, EL + 1), Vector2i(EL, WR), Vector2i(EL + 1, WR + 1), Vector2i(WR, TIP), Vector2i(WR + 1, TIP + 1), Vector2i(SH, SH + 1),
	Vector2i(WAIST, HIGH), Vector2i(WAIST + 1, HIGH + 1), Vector2i(CORE, NECK)]
## Raio no começo e no fim de cada cápsula, em U.
const GIRTH: Array[Vector2] = [Vector2(0.45, 0.50), Vector2(0.45, 0.50), Vector2(0.27, 0.25), Vector2(0.39, 0.39),
	Vector2(0.43, 0.25), Vector2(0.43, 0.25), Vector2(0.31, 0.19), Vector2(0.31, 0.19), Vector2(0.22, 0.16), Vector2(0.22, 0.16),
	Vector2(0.26, 0.18), Vector2(0.26, 0.18), Vector2(0.19, 0.16), Vector2(0.19, 0.16), Vector2(0.19, 0.20), Vector2(0.19, 0.20), Vector2(0.30, 0.30),
	Vector2(0.50, 0.46), Vector2(0.50, 0.46), Vector2(0.52, 0.32)]
## Atleta com que os raios acima foram medidos: cintura, bacia, antebraço, coxa e panturrilha, em U dele.
const MODEL := {"waist": 0.424, "hips": 0.463, "forearm": 0.167, "calf": 0.325}
## Quanto cada ponto cede no empurrão. O tronco anda inteiro e pesa mais.
const GIVE: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.8, 1.0, 1.0, 0.0, 0.0, 0.7, 0.7, 1.0, 1.0, 1.2, 1.2, 0.0, 0.0, 0.0, 0.0, 0.0, 1.1, 1.1, 1.2, 1.2, 0.0, 0.0, 0.0, 0.0, 0.8, 0.8]
const TRUNK := 0.12
const KNEE_IN := 0.75
const KNEE_OUT := 1.45
## A carne cede um pouco no aperto, e a mão que segura fecha em volta.
const FLESH := 0.02
const GRASP := 0.03
const SNUG := 0.6
const HOOK := 0.74
const PINNED := 0.15
## Quanto disso vale agora: na gravação o braço está ali de propósito, e quem abre o espaço é o peito.
var pinned := PINNED
const HUG := 0.14
## Quanto o tronco cede no aperto. No movimento gravado as pernas já estão onde deviam, e quem abre lugar para o corpo
## mais largo é o tronco.
var yielding := 1.0
const TURNS := 10
const SCAN := 4 ## De quantas em quantas voltas todos os pares são olhados; no meio, só os que estão se tocando.
const PULL := 4.0 ## O desvio que não faz mais falta some nesse ritmo (1/s).
const CARRY := 1.5 ## O mais que o tronco sai do lugar da ficha, em U.
const SETTLE := 24.0 ## Com que pressa o tronco vai para o lugar em que cabe, em 1/s.
const HEAVE := 110.0 ## O mais que ele acelera nesse caminho, em U/s² (cerca de 2,4 g).
const ORBIT := 9.0 ## Quanto um tronco roda em volta do outro, em rad/s.
const SPEED := 16.0 ## O mais que o tronco anda na tela, em U/s.
const SWING := 13.0 ## Quanto cada osso pode girar para sair do outro, em rad/s.
const LEG_V := 15.0 ## E o mais que perna e braço giram na tela, somado o movimento deles.
const ARM_V := 24.0
const HINGE_V := 20.0 ## O mais que o joelho roda em torno da perna para voltar ao lado certo.
const TWIST := 1.1 ## Quanto o cotovelo pode rodar em torno da linha do ombro à mão.
const BONES: Array[Vector2i] = [Vector2i(HP, KN), Vector2i(HP + 1, KN + 1), Vector2i(KN, AN), Vector2i(KN + 1, AN + 1), Vector2i(AN, TO), Vector2i(AN + 1, TO + 1),
	Vector2i(SH, EL), Vector2i(SH + 1, EL + 1), Vector2i(EL, WR), Vector2i(EL + 1, WR + 1)]

## O desvio de cada corpo no quadro anterior: quanto o tronco andou e quanto cada osso girou.
var _shift: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _pace: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## A velocidade dele, em U/s.
var _turn: Array = [[], []]
var _seen: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _way := {}
## A mão que encosta no outro: a direção para fora da pele dele, com o tamanho dizendo quão perto está.
var touch: Array[PackedVector3Array] = [PackedVector3Array([Vector3.ZERO, Vector3.ZERO]), PackedVector3Array([Vector3.ZERO, Vector3.ZERO])]
## De que lado do tronco do segundo atleta está o tronco do primeiro. Na inversão, um roda por cima do outro.
var _line := Vector3.ZERO
var _roll := Vector3.ZERO
## Pegada fechada: quem estrangula e com qual braço, e quem segura o braço do outro. Ali a carne cede mais,
## senão o antebraço sai do pescoço e a mão solta o punho que ela defende.
var choke := Vector2i(-1, -1)
## Enquanto os dois se movem por um caminho gravado o desvio acompanha de perto; parados, ele assenta devagar.
var brisk := 1.0
var grab := -1
var hauled := false ## Um derruba o outro: quem entra está com o ombro colado nele até a lona.
## A joelhada: quem bate, com qual perna, e quanto ela já entrou (0 a 1). A perna afunda no alvo em vez de abrir espaço.
var knee := Vector2i(-1, -1)
var knee_in := 0.0
const DENT := 0.62
## Os raios de cada um dos dois atletas: a barriga do peso-pesado chega antes da do peso-médio.
var girth: Array = [GIRTH, GIRTH]
var _asked: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()] ## O último pedido e a resposta dele.
var _given: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _held := Vector2.ZERO ## Quanto a pegada de cada atleta no braço do outro já fechou.
## Quanto o par mais fundo ainda entra no outro na tela, de 0 a 1: aí os corpos se soltam mais depressa.
var _deep := 0.0
const DEEP := Vector2(0.30, 0.52)
const HASTE := 1.0
var _stuck := {} ## Há quanto tempo cada par não consegue se soltar.
## Os dois corpos como foram gravados, antes de ganharem o tamanho destes atletas. Ali quase nada se atravessa: é por eles
## que se sabe de que lado do outro cada parte passa. Vazio quando a pose vem de ficha.
var guide: Array[PackedVector3Array] = []
const SURE := 0.3 ## A partir de que fração da folga necessária a gravação diz o lado sem dúvida.


## Ajusta os raios ao corpo medido na malha (`apart_3d.gd`). Só o que engorda ou afina de um atleta para outro.
## `own` são as medidas que o jogador mudou nas réguas do criador (`Sculpt`): passam do que o elenco tem, e aí coxa, braço,
## peito, ombro e pescoço também contam.
func fit(i: int, waist: float, hips: float, forearm: float, calf: float, own := {}) -> void:
	var w := clampf(waist / float(MODEL.waist), 0.94, 1.45)
	var h := clampf(hips / float(MODEL.hips), 0.94, 1.35)
	var f := clampf(forearm / float(MODEL.forearm), 0.90, 1.30)
	var c := clampf(calf / float(MODEL.calf), 0.90, 1.30)
	var out: Array[Vector2] = GIRTH.duplicate()
	for s in 2:
		out[s] = GIRTH[s] * Vector2(h, w)
		out[17 + s] = GIRTH[17 + s] * Vector2(w, 1.0)
		out[6 + s] = GIRTH[6 + s] * Vector2(c, 1.0)
		out[12 + s] = GIRTH[12 + s] * Vector2(f, 1.0)
	out[19] = GIRTH[19] * Vector2(w, 1.0)
	if not own.is_empty():
		var chest := maxf(float(own.get("chest", 1.0)), float(own.get("chest_depth", 1.0)))
		var thigh := float(own.get("thigh", 1.0))
		for s in 2:
			out[4 + s] = GIRTH[4 + s] * Vector2(thigh, lerpf(1.0, thigh, 0.35))
			out[10 + s] = GIRTH[10 + s] * lerpf(1.0, float(own.get("arm", 1.0)), 0.9)
			out[17 + s].y *= chest
		out[16] = GIRTH[16] * lerpf(1.0, maxf(chest, float(own.get("arm", 1.0))), 0.5)
		out[19].y *= chest
		out[2] = GIRTH[2] * Vector2(float(own.get("neck", 1.0)), 1.0)
	girth[i] = out


func clear() -> void:
	_pace = [Vector3.ZERO, Vector3.ZERO]
	_shift = [Vector3.ZERO, Vector3.ZERO]
	_turn = [[], []]
	_seen = [PackedVector3Array(), PackedVector3Array()]
	_way.clear()
	_line = Vector3.ZERO
	_stuck.clear()
	choke = Vector2i(-1, -1)
	grab = -1
	knee_in = 0.0
	_held = Vector2.ZERO
	_asked = [PackedVector3Array(), PackedVector3Array()]
	touch = [PackedVector3Array([Vector3.ZERO, Vector3.ZERO]), PackedVector3Array([Vector3.ZERO, Vector3.ZERO])]


## Separa os dois corpos deste quadro, no lugar. `gaze` é para onde cada rosto olha, `spine` a
## direção da bacia e do peito, `held` quanto cada perna está apoiada de joelho e `quick` quem bate e com qual braço.
func part(shown: Array, units: PackedFloat32Array, gaze: Array[Vector3], spine: Array, held: Array[Vector2], dt: float, quick := Vector2i(-1, -1)) -> void:
	# O mesmo instante pedido de novo devolve a mesma pose.
	if dt <= 0.0 and _same(_asked[0], shown[0]) and _same(_asked[1], shown[1]):
		shown[0] = _given[0].duplicate()
		shown[1] = _given[1].duplicate()
		return
	_asked = [(shown[0] as PackedVector3Array).duplicate(), (shown[1] as PackedVector3Array).duplicate()]
	var a := _full(shown[0], units[0], gaze[0], spine[0])
	var b := _full(shown[1], units[1], gaze[1], spine[1])
	var raw: Array[PackedVector3Array] = [a.duplicate(), b.duplicate()]
	var sides := raw
	var sure := 0.9
	if guide.size() == 2:
		sides = [_full(guide[0], units[0], gaze[0], spine[0]), _full(guide[1], units[1], gaze[1], spine[1])]
		sure = SURE
	var size: Array[PackedFloat32Array] = [_lengths(a), _lengths(b)]
	var keep := exp(-dt * PULL)
	for i in 2:
		if (_turn[i] as Array).is_empty():
			for n in BONES.size():
				(_turn[i] as Array).append(Quaternion.IDENTITY)
	# A conta parte do desvio de antes um pouco menor: o que não faz mais falta vai sumindo.
	a = _turned(raw[0], 0, units[0], keep)
	b = _turned(raw[1], 1, units[1], keep)
	if guide.is_empty():
		_unstick(dt)
	# Nas costas com os ganchos o peito fica colado (`HUG`) e a carne dos dois achata: o que sobra de barriga não abre
	# espaço ali, só empurrava os ganchos para dentro das coxas de quem está preso.
	var ga: Array[Vector2] = girth[0] if grab < 0 else GIRTH
	var gb: Array[Vector2] = girth[1] if grab < 0 else GIRTH
	var pairs := _close(a, b, units)
	# O que não muda de uma volta para a outra é resolvido uma vez só por par: é a conta mais pesada do chão e do clinch.
	var first := PackedVector3Array()
	var spare := PackedFloat64Array()
	var bulk := PackedByteArray()
	var flesh := units[0] + units[1]
	var loose_hold := choke.x < 0 and grab < 0 and knee_in <= 0.0
	for at in pairs:
		var ca := CAPS[at / PARTS]
		var cb := CAPS[at % PARTS]
		var near := Geometry3D.get_closest_points_between_segments(sides[0][ca.x], sides[0][ca.y], sides[1][cb.x], sides[1][cb.y])
		first.append(near[0] - near[1])
		var m := at / PARTS
		var n := at % PARTS
		spare.append((GRASP if m == 14 or m == 15 or n == 14 or n == 15 else FLESH) * flesh)
		bulk.append(1 if GIVE[ca.x] + GIVE[ca.y] + GIVE[cb.x] + GIVE[cb.y] == 0.0 else 0)
	var all_pairs := PackedInt32Array(range(pairs.size()))
	var rolling := _orbit(sides, units, dt)
	var busy := all_pairs
	for turn in TURNS:
		var clear_now := true
		var whole := turn % SCAN == 0 or turn == TURNS - 1
		if whole:
			busy = PackedInt32Array()
		for row in (all_pairs if whole else busy):
			var at := pairs[row]
			var m := at / PARTS
			var n := at % PARTS
			var ca := CAPS[m]
			var cb := CAPS[n]
			var near := Geometry3D.get_closest_points_between_segments(a[ca.x], a[ca.y], b[cb.x], b[cb.y])
			var s := _along(near[0], a[ca.x], a[ca.y])
			var t := _along(near[1], b[cb.x], b[cb.y])
			var need := lerpf(ga[m].x, ga[m].y, s) * units[0] + lerpf(gb[n].x, gb[n].y, t) * units[1]
			need -= spare[row]
			if not loose_hold:
				need *= _snug(m, n)
			var away := near[0] - near[1]
			var gap := away.length()
			var dir := away / gap if gap > 0.0001 else Vector3.UP
			if gap > need * 1.25 and bulk[row] == 0 and away.dot(first[row]) >= 0.0 and not _way.has(at):
				# Longe e do lado certo: nada a fazer, e é o caso da maioria.
				continue
			var plain := first[row]
			var apart := plain.length()
			if bulk[row] == 1:
				# Tronco com tronco: quem a ficha pôs por cima fica por cima.
				if rolling:
					dir = _line
					gap = away.dot(dir)
				elif apart > 0.05 * need and away.dot(plain) < 0.85 * gap * apart:
					dir = plain / apart
					gap = away.dot(dir)
			elif apart > sure * need and away.dot(plain) < 0.0:
				# O membro ficou do lado errado do outro corpo: volta para onde a ficha o quer.
				dir = plain / apart
				gap = away.dot(dir)
			elif _way.has(at):
				# Quem já estava de um lado continua dele, a não ser que tenha passado de vez.
				var was: Vector3 = _way[at]
				var side := away.dot(was)
				if side < 0.0 and side > -0.8 * need:
					dir = was
					gap = side
			if whole and gap < need * 1.12:
				busy.append(row)
			if gap >= need:
				if gap > need * 1.25:
					_way.erase(at)
				continue
			_way[at] = dir
			if turn == TURNS - 1 and need - gap > 0.28 * need:
				_stuck[at] = float(_stuck.get(at, 0.0)) + dt
			clear_now = false
			var wa0 := _weight(ca.x, held[0]) * (yielding if GIVE[ca.x] == 0.0 else 1.0)
			var wa1 := _weight(ca.y, held[0]) * (yielding if GIVE[ca.y] == 0.0 else 1.0)
			var wb0 := _weight(cb.x, held[1]) * (yielding if GIVE[cb.x] == 0.0 else 1.0)
			var wb1 := _weight(cb.y, held[1]) * (yielding if GIVE[cb.y] == 0.0 else 1.0)
			# O braço preso entre os dois troncos cede; ele não abre espaço empurrando o peito.
			if m >= 10 and m <= 15 and GIVE[cb.x] == 0.0:
				wb0 *= pinned
				wb1 *= pinned
			elif n >= 10 and n <= 15 and GIVE[ca.x] == 0.0:
				wa0 *= pinned
				wa1 *= pinned
			var all := wa0 * (1.0 - s) * (1.0 - s) + wa1 * s * s + wb0 * (1.0 - t) * (1.0 - t) + wb1 * t * t
			if all < 0.01:
				continue
			var push := dir * (need - gap) / all
			_move(a, ca.x, push * wa0 * (1.0 - s))
			_move(a, ca.y, push * wa1 * s)
			_move(b, cb.x, -push * wb0 * (1.0 - t))
			_move(b, cb.y, -push * wb1 * t)
		if clear_now:
			if whole:
				break
			continue
		a = _whole(a, raw[0], units[0], size[0])
		b = _whole(b, raw[1], units[1], size[1])
	# Ceder uma parte de cada vez: o encaixe assenta em vez de tremer.
	# Com a pegada fechada nas costas a pressa soltaria os ganchos.
	var haste := brisk * (1.0 + HASTE * _deep if grab < 0 else 1.0)
	var soft := 1.0 - exp(-dt * 42.0 * haste)
	var firm := 1.0 - exp(-dt * 52.0 * haste)
	var ends: Array[PackedVector3Array] = [a, b]
	if grab >= 0:
		# Peito colado nas costas: o braço que ficou no meio não descola um tronco do outro.
		var off := (a[HIP] - raw[0][HIP]) - (b[HIP] - raw[1][HIP])
		var extra := (off - off.limit_length(HUG * units[grab])) * 0.5
		_move(a, HIP, -extra)
		_move(b, HIP, extra)
	for i in 2:
		var to := a if i == 0 else b
		# O tronco tem massa: ganha e perde velocidade aos poucos até o lugar em que os dois cabem. Ir direto ao pedido de cada
		# quadro, que muda com a mão e o joelho do outro, fazia a cabeça e a bacia tremerem na lona.
		var spot := to[HIP] - raw[i][HIP]
		if grab >= 0 or hauled or _held != Vector2.ZERO:
			# Com o peito colado nas costas os dois são um corpo só: a pegada não espera.
			var moved := (_shift[i] + (spot - _shift[i]) * soft).limit_length(CARRY * units[i])
			_pace[i] = (moved - _shift[i]) / maxf(dt, 0.001)
			_shift[i] = moved
		elif dt > 0.0:
			var rate := SETTLE * haste
			var gap := _shift[i] - spot
			var ahead := (_pace[i] + gap * rate) * dt
			var fade := exp(-rate * dt)
			var next := spot + (gap + ahead) * fade
			var pace := (next - _shift[i]) / dt
			pace = _pace[i] + (pace - _pace[i]).limit_length(HEAVE * haste * haste * units[i] * dt)
			var moved := (_shift[i] + pace * dt).limit_length(CARRY * units[i])
			_pace[i] = (moved - _shift[i]) / dt
			_shift[i] = moved
		if _seen[i].size() > BONES.size():
			var was := _seen[i][BONES.size()]
			_shift[i] = was + (raw[i][HIP] + _shift[i] - was).limit_length(SPEED * haste * units[i] * dt) - raw[i][HIP]
		for n in BONES.size():
			var bone := BONES[n]
			var plain := raw[i][bone.x].direction_to(raw[i][bone.y])
			var now: Vector3 = (_turn[i][n] as Quaternion) * plain
			var goal := to[bone.x].direction_to(to[bone.y])
			var angle := now.angle_to(goal)
			if angle < PI - 0.02 and not plain.is_zero_approx() and not goal.is_zero_approx():
				now = now.slerp(goal, minf(firm, SWING * haste * dt / maxf(angle, 0.0001))).normalized()
			if _seen[i].size() > BONES.size() and not (quick.x == i and n >= 6 and n % 2 == quick.y):
				var before := _seen[i][n].angle_to(now)
				var most := (LEG_V if n < 6 else ARM_V) * haste * dt
				if before > most and before < PI - 0.02:
					now = _seen[i][n].slerp(now, most / before).normalized()
			_turn[i][n] = _between(plain, now)
		var out := _turned(raw[i], i, units[i])
		# Cada osso girou no ritmo dele: no caminho, a canela podia passar para a frente da coxa.
		for s in 2:
			_hinge(out, raw[i], s, true, HINGE_V * dt)
			for n: int in [s, s + 2]:
				_turn[i][n] = _between(raw[i][BONES[n].x].direction_to(raw[i][BONES[n].y]), out[BONES[n].x].direction_to(out[BONES[n].y]))
		_ends(out, units[i])
		_seen[i].resize(BONES.size() + 1)
		_seen[i][BONES.size()] = out[HIP]
		for n in BONES.size():
			_seen[i][n] = out[BONES[n].x].direction_to(out[BONES[n].y])
		shown[i] = out.slice(0, LooseBody.COUNT)
		ends[i] = out
	for i in 2:
		_held[i] = move_toward(_held[i], 1.0 if grab == i else 0.0, dt * 5.0)
		if _held[i] > 0.0:
			_regrip(ends, raw, size[i], i, units[i])
			shown[i] = ends[i].slice(0, LooseBody.COUNT)
	_deep = 0.0
	for at in pairs:
		var ca := CAPS[at / PARTS]
		var cb := CAPS[at % PARTS]
		var near := Geometry3D.get_closest_points_between_segments(ends[0][ca.x], ends[0][ca.y], ends[1][cb.x], ends[1][cb.y])
		var need := lerpf(ga[at / PARTS].x, ga[at / PARTS].y, _along(near[0], ends[0][ca.x], ends[0][ca.y])) * units[0]
		need += lerpf(gb[at % PARTS].x, gb[at % PARTS].y, _along(near[1], ends[1][cb.x], ends[1][cb.y])) * units[1]
		_deep = maxf(_deep, smoothstep(DEEP.x, DEEP.y, (need - near[0].distance_to(near[1])) / (0.5 * (units[0] + units[1]))))
	_given = [(shown[0] as PackedVector3Array).duplicate(), (shown[1] as PackedVector3Array).duplicate()]
	for i in 2:
		for s in 2:
			var to := Vector3.ZERO if quick.x == i and s == quick.y else _palm(ends[i], ends[1 - i], s, units[i], units[1 - i], girth[1 - i])
			touch[i][s] = touch[i][s].lerp(to, 1.0 - exp(-dt * 14.0))


## Para onde fica a pele do outro debaixo desta mão. O comprimento vai de 0, longe, a 1, encostada.
static func _palm(me: PackedVector3Array, foe: PackedVector3Array, s: int, u: float, other: float, skin: Array[Vector2]) -> Vector3:
	var out := Vector3.ZERO
	var least := 0.45 * u
	for n in PARTS:
		if n >= 14 and n <= 15:
			continue
		var c := CAPS[n]
		var near := Geometry3D.get_closest_points_between_segments(me[WR + s], me[TIP + s], foe[c.x], foe[c.y])
		var off := near[0] - near[1]
		var gap := off.length() - lerpf(skin[n].x, skin[n].y, _along(near[1], foe[c.x], foe[c.y])) * other
		if gap < least and not off.is_zero_approx():
			least = gap
			out = off.normalized()
	return out * (1.0 - smoothstep(0.2 * u, 0.45 * u, least))


## Quando a ficha troca quem está por cima, a reta de um tronco ao outro viraria de uma vez e um passaria por
## dentro do outro. Aqui ela roda em volta do corpo. Diz se ainda está rodando.
func _orbit(raw: Array[PackedVector3Array], units: PackedFloat32Array, dt: float) -> bool:
	var near := Geometry3D.get_closest_points_between_segments(raw[0][HIP], raw[0][NECK], raw[1][HIP], raw[1][NECK])
	var off := near[0] - near[1]
	var u := (units[0] + units[1]) * 0.5
	var gap := off.length()
	if gap < 0.03 * u:
		return not _line.is_zero_approx()
	var to := off / gap
	# Com os dois eixos quase juntos a direção da ficha não diz nada: vale a de antes.
	var close := gap < 0.6 * u
	var step := ORBIT * dt * smoothstep(0.03, 0.4, gap / u)
	if _line.is_zero_approx() or gap > 1.7 * u:
		_line = to
		return false
	var angle := _line.angle_to(to)
	if angle <= step:
		_line = to
		_roll = Vector3.ZERO
		return close
	var axis := _line.cross(to)
	if angle > 2.4:
		if _roll.is_zero_approx():
			_roll = raw[1][HIP].direction_to(raw[1][NECK])
			if axis.dot(_roll) < 0.0:
				_roll = -_roll
		axis = _roll.slide(_line)
	if axis.length_squared() < 0.0001:
		axis = _line.cross(Vector3.UP if absf(_line.y) < 0.9 else Vector3.RIGHT)
	_line = _line.rotated(axis.normalized(), step).normalized()
	return true


static func _same(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	if a.size() != b.size():
		return false
	for n in a.size():
		if a[n].distance_squared_to(b[n]) > 0.000001:
			return false
	return true


## A mão que segura o braço do outro vai junto com ele: o punho volta ao mesmo ponto do antebraço em que a ficha o pôs.
func _regrip(ends: Array[PackedVector3Array], raw: Array[PackedVector3Array], size: PackedFloat32Array, i: int, u: float) -> void:
	var me := ends[i]
	var foe := ends[1 - i]
	var old := raw[1 - i]
	for s in 2:
		var arm := 0
		var least := INF
		for k in 2:
			var gap := raw[i][TIP + s].distance_to(Geometry3D.get_closest_point_to_segment(raw[i][TIP + s], old[EL + k], old[WR + k]))
			if gap < least:
				least = gap
				arm = k
		if least > 0.9 * u:
			continue
		var by := _along(raw[i][TIP + s], old[EL + arm], old[WR + arm])
		var turn := _between(old[EL + arm].direction_to(old[WR + arm]), foe[EL + arm].direction_to(foe[WR + arm]))
		var to := me[WR + s].lerp(foe[EL + arm].lerp(foe[WR + arm], by) + turn * (raw[i][WR + s] - old[EL + arm].lerp(old[WR + arm], by)), _held[i] * (1.0 - smoothstep(0.7 * u, 0.9 * u, least)))
		var one := size[s * 5 + 3]
		var two := size[s * 5 + 4]
		# A palma fica por fora do antebraço que ela segura.
		var palm := to + me[EL + s].direction_to(to) * 0.24 * u
		var out := palm - Geometry3D.get_closest_point_to_segment(palm, foe[EL + arm], foe[WR + arm])
		if out.length() < 0.24 * u and not out.is_zero_approx():
			to += out.normalized() * (0.24 * u - out.length()) * _held[i]
		var line := to - me[SH + s]
		var far := clampf(line.length(), absf(one - two) + 0.01 * u, one + two - 0.005 * u)
		var dir := line.normalized()
		var bend := (me[EL + s] - me[SH + s]).slide(dir)
		if dir.is_zero_approx() or bend.length_squared() < 0.0001 * u * u:
			continue
		var near := (one * one - two * two + far * far) / (2.0 * far)
		me[EL + s] = me[SH + s] + dir * near + bend.normalized() * sqrt(maxf(0.0, one * one - near * near))
		me[WR + s] = me[SH + s] + dir * far
	_ends(me, u)
	ends[i] = me


## Quanto do volume dos dois vale nesta parte da pegada.
func _snug(m: int, n: int) -> float:
	if choke.x >= 0:
		var arm := m if choke.x == 0 else n
		if arm in [12 + choke.y, 14 + choke.y] and (n if choke.x == 0 else m) in [2, 3, 16, 19]:
			return SNUG
	if grab >= 0:
		var hand := m if grab == 0 else n
		if hand >= 12 and hand <= 15 and (n if grab == 0 else m) in [12, 13, 14, 15]:
			return SNUG
		# O gancho aperta a coxa de quem está preso.
		if hand in [4, 5] and (n if grab == 0 else m) in [6, 7, 8, 9]:
			return HOOK
	if knee_in > 0.0:
		var limb := m if knee.x == 0 else n
		if limb in [4 + knee.y, 6 + knee.y, 8 + knee.y]:
			return lerpf(1.0, DENT, knee_in)
	return 1.0


## Um braço preso entre dois lugares não sai empurrado sempre para o mesmo lado: passado um instante, tenta o
## outro. Só uma vez por contato, para não ficar indo e voltando.
func _unstick(dt: float) -> void:
	for at: int in _stuck.keys():
		if not _way.has(at):
			_stuck.erase(at)
		elif float(_stuck[at]) > 0.2 and float(_stuck[at]) < 9.0:
			_way[at] = -(_way[at] as Vector3)
			_stuck[at] = 9.0


static func _between(from: Vector3, to: Vector3) -> Quaternion:
	return Quaternion.IDENTITY if from.dot(to) > 0.999999 or from.dot(to) < -0.9999 else Quaternion(from, to)


## O corpo com o desvio guardado: o tronco anda e cada osso gira, sempre com o mesmo comprimento.
func _turned(raw: PackedVector3Array, i: int, u: float, keep := 1.0) -> PackedVector3Array:
	var p := raw.duplicate()
	_move(p, HIP, _shift[i] * keep)
	for n in BONES.size():
		var bone := BONES[n]
		var spin: Quaternion = _turn[i][n]
		if keep < 1.0:
			spin = Quaternion.IDENTITY.slerp(spin, keep)
		p[bone.y] = p[bone.x] + spin * (raw[bone.y] - raw[bone.x])
		var least := LooseBody.RADIUS[bone.y] * u
		if p[bone.y].y < least:
			p[bone.y] = _above(p[bone.x], p[bone.y], minf(least, raw[bone.y].y))
	_ends(p, u)
	return p


static func _above(o: Vector3, at: Vector3, least: float) -> Vector3:
	var length := o.distance_to(at)
	var rise := clampf(maxf(at.y, least) - o.y, -length, length)
	var flat := (at - o).slide(Vector3.UP)
	if flat.is_zero_approx():
		flat = Vector3.RIGHT
	return o + flat.normalized() * sqrt(maxf(0.0, length * length - rise * rise)) + Vector3.UP * rise


## As pontas que acompanham os ossos: a mão no antebraço, os dedos do pé e a panturrilha.
static func _ends(p: PackedVector3Array, u: float) -> void:
	for s in 2:
		p[TIP + s] = p[WR + s] + p[EL + s].direction_to(p[WR + s]) * 0.26 * u
		p[TOE + s] = p[TO + s] + p[AN + s].direction_to(p[TO + s]) * 0.14 * u
		p[CALF + s] = _calf(p, s, u)


static func _along(p: Vector3, a: Vector3, b: Vector3) -> float:
	var line := b - a
	var l := line.length_squared()
	return 0.0 if l < 0.000001 else clampf((p - a).dot(line) / l, 0.0, 1.0)


static func _weight(n: int, held: Vector2) -> float:
	if GIVE[n] == 0.0:
		return TRUNK
	if n >= KN and n < TO or n >= CALF:
		return GIVE[n] * (1.0 - 0.75 * held[1 - n % 2 if n < CALF else n % 2])
	return GIVE[n]


static func _move(p: PackedVector3Array, n: int, by: Vector3) -> void:
	if GIVE[n] > 0.0:
		p[n] += by
		if n >= CALF:
			p[n - CALF + KN] += by
		elif n >= TOE:
			p[n - TOE + TO] += by
		return
	for k: int in [HIP, NECK, HEAD, SH, SH + 1, HP, HP + 1, LOW, LOW + 1, HIGH, HIGH + 1, WAIST, WAIST + 1, CORE, SKULL, NAPE]:
		p[k] += by


static func _full(p: PackedVector3Array, u: float, look: Vector3, spine: Array) -> PackedVector3Array:
	var out := barrel(p, u, spine)
	_ends(out, u)
	out[SKULL] = p[HEAD] + (look * 0.12 - p[NECK].direction_to(p[HEAD]) * 0.08) * u
	out[NAPE] = p[HEAD] - look * 0.17 * u
	return out


## Só os pontos do tronco.
static func barrel(p: PackedVector3Array, u: float, spine: Array) -> PackedVector3Array:
	var out := p.duplicate()
	out.resize(COUNT)
	var up := (p[NECK] - p[HIP]).normalized()
	var hips := (p[HP] - p[HP + 1]).slide(up).normalized() * 0.18 * u
	var chest := (p[SH] - p[SH + 1]).slide(up).normalized() * 0.28 * u
	var top := p[HIP].lerp(p[NECK], 0.80)
	# A coluna curva: a cintura fica entre a reta da bacia e a do peito.
	var half := p[HIP].distance_to(p[NECK]) * 0.55
	var waist := (p[HIP] + (spine[0] as Vector3).normalized() * half + p[NECK] - (spine[1] as Vector3).normalized() * (p[HIP].distance_to(p[NECK]) - half)) * 0.5
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		out[LOW + s] = p[HIP] + hips * side
		out[HIGH + s] = top + chest * side
		out[WAIST + s] = waist + chest * side
	out[CORE] = waist
	return out


## A panturrilha fica atrás do osso, do lado para onde o joelho dobra.
static func _calf(p: PackedVector3Array, s: int, u: float) -> Vector3:
	var line := p[KN + s].direction_to(p[AN + s])
	return p[KN + s] + line * 0.25 * u + ((p[HP + s] - p[KN + s]).slide(line) / u * 0.4).limit_length(0.13) * u


static func _lengths(p: PackedVector3Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for s in 2:
		out.append_array([p[HP + s].distance_to(p[KN + s]), p[KN + s].distance_to(p[AN + s]), p[AN + s].distance_to(p[TO + s]),
			p[SH + s].distance_to(p[EL + s]), p[EL + s].distance_to(p[WR + s])])
	return out


## Os ossos de volta ao comprimento deles, com nada abaixo da lona e as juntas do lado certo.
static func _whole(p: PackedVector3Array, raw: PackedVector3Array, u: float, size: PackedFloat32Array) -> PackedVector3Array:
	var sink := 0.0
	for k: int in [HIP, NECK, HEAD, SH, SH + 1]:
		sink = maxf(sink, minf(LooseBody.RADIUS[k] * u, 0.24 * u if k >= SH else 9.0) - p[k].y)
	if sink > 0.0:
		_move(p, HIP, Vector3.UP * sink)
	for s in 2:
		_chain(p, HP + s, KN + s, AN + s, size[s * 5], size[s * 5 + 1], u)
		_chain(p, SH + s, EL + s, WR + s, size[s * 5 + 3], size[s * 5 + 4], u)
		_hinge(p, raw, s, true)
		_hinge(p, raw, s, false)
		p[TO + s].y = maxf(p[TO + s].y, LooseBody.RADIUS[TO] * u)
		p[TO + s] = p[AN + s] + p[AN + s].direction_to(p[TO + s]) * size[s * 5 + 2]
	_ends(p, u)
	return p


## O empurrão gira o joelho e o cotovelo em torno da linha da perna e do braço, mas só até onde a junta
## vai: o joelho aponta para a frente ou para fora da bacia, e o cotovelo não passa para o outro lado.
static func _hinge(p: PackedVector3Array, raw: PackedVector3Array, s: int, leg: bool, most := TAU) -> void:
	var o := (HP if leg else SH) + s
	var m := (KN if leg else EL) + s
	var e := (AN if leg else WR) + s
	var line := p[o].direction_to(p[e])
	var bend := (p[m] - p[o]).slide(line)
	if bend.length_squared() < 0.0004:
		return
	var from: Vector3
	var low := -TWIST
	var high := TWIST
	if leg:
		var hips := p[HP] - p[HP + 1]
		var across := hips.slide(line)
		if across.length() < 0.25 * hips.length():
			return
		from = across.normalized().cross(line)
		low = -KNEE_IN if s == 0 else -KNEE_OUT
		high = KNEE_OUT if s == 0 else KNEE_IN
		# `across` aponta para fora na perna 0 e para dentro na 1.
		var way := from.cross(across).dot(line)
		if way < 0.0:
			var t := low
			low = -high
			high = -t
	else:
		from = Quaternion(raw[o].direction_to(raw[e]), line) * (raw[m] - raw[o]).slide(raw[o].direction_to(raw[e])) if raw[o].direction_to(raw[e]).dot(line) > -0.99 else bend
		if from.length_squared() < 0.0004:
			return
	var off := from.signed_angle_to(bend, line)
	var to := clampf(off, low, high)
	if absf(to - off) > PI:
		to = low if to == high else high
	if to != off:
		p[m] += bend.rotated(line, clampf(to - off, -most, most)) - bend


static func _chain(p: PackedVector3Array, o: int, m: int, e: int, one: float, two: float, u: float) -> void:
	# O meio cede metade para o extremo ficar perto de onde foi posto.
	var line := p[e] - p[m]
	p[m] += line.normalized() * (line.length() - two) * 0.5
	p[m].y = maxf(p[m].y, minf(LooseBody.RADIUS[m] * u, p[o].y + one))
	p[m] = p[o] + p[o].direction_to(p[m]) * one
	p[e].y = maxf(p[e].y, LooseBody.RADIUS[e] * u)
	p[e] = p[m] + p[m].direction_to(p[e]) * two


## Os pares perto o bastante para se tocar neste quadro, com folga para o que os empurrões andam.
func _close(a: PackedVector3Array, b: PackedVector3Array, units: PackedFloat32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var mid := PackedVector3Array()
	var span := PackedFloat32Array()
	for n in PARTS:
		mid.append((b[CAPS[n].x] + b[CAPS[n].y]) * 0.5)
		span.append(b[CAPS[n].x].distance_to(b[CAPS[n].y]) * 0.5 + float(girth[1][n].x) * units[1])
	for m in PARTS:
		var o := (a[CAPS[m].x] + a[CAPS[m].y]) * 0.5
		var r := a[CAPS[m].x].distance_to(a[CAPS[m].y]) * 0.5 + float(girth[0][m].x) * units[0] + 0.15 * units[0]
		for n in PARTS:
			var most := r + span[n]
			if o.distance_squared_to(mid[n]) < most * most:
				out.append(m * PARTS + n)
			elif _way.has(m * PARTS + n):
				_way.erase(m * PARTS + n)
	return out
