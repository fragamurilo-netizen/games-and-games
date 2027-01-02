extends "res://scripts/ui/fight2d/mat_3d.gd"
## A luta de chão com movimento de verdade. As quedas inteiras (a entrada, a tirada da lona, a caída e a acomodação), as
## passagens, as raspagens e as trocas de pegada tocam os caminhos de `grapple_clips.gd`, feitos de poses reais de dois
## corpos. Aqui os caminhos viram os corpos desta luta: cada um com o tronco, o braço e a perna dele, a mão e o pé no
## lugar certo do corpo do outro. Golpe, finalização e grade continuam nas fichas de `mat_positions.gd` e `mat_fins.gd`;
## a troca entre uma coisa e outra é misturada pela base.
const Clips := preload("res://scripts/ui/fight2d/grapple_clips.gd")
const J := Clips.J

## Na gravação, em metros: o quadril de quem está ereto, do quadril ao pescoço, e do tornozelo à sola.
const TALL := 0.958
const SPINE := 0.608
const SOLE := 0.080
## O pé chapado na malha: o tornozelo fica a este tanto da lona e a ponta aponta um pouco para baixo, em U e radianos.
const FLAT_FOOT := 0.07
const TOE_DOWN := 0.127
## A batida das costas na lona cai nesta fase do lance: é dela que saem o som e o tranco da câmera.
const LANDS := 0.66
## Velocidade de quem fecha a distância para a queda, em U por segundo, e a mistura de saída da pose em pé.
const CLOSE_V := 9.0
const BLEND_S := 0.26
## O quanto uma junta do outro puxa a mão ou o pé que está encostado nela, em U: dentro do primeiro manda inteira,
## depois do segundo não manda nada.
const GRIP_NEAR := 0.75
const GRIP_FAR := 1.7

var _take: Clips.Take = null
var _take_t := 0.0
## O instante da gravação em que ela começa: quem já desceu a base para entrar não volta a ficar ereto.
var _take_from := 0.0
var _take_act := -1
## Segundos da gravação por segundo de luta, até a lona e depois dela.
var _rate := 1.0
var _tail := 1.0
## Quanto a queda é apressada além do natural para caber no lance, com os membros junto.
var _force := 1.0
## Espera, em segundos, enquanto quem ataca fecha a distância.
var _lead := 0.0
## Qual atleta está no corpo 0 da gravação.
var _who := 0
## Ele entrou nas pernas vindo de longe, e não de uma pegada.
var _shot := false
## Da gravação (metros) para a lona.
var _spot := Transform3D.IDENTITY
## A pose em que a gravação parou, em metros. Vazia quando a dupla está nas fichas.
var _still := PackedVector3Array()
var _node := -1
var _node_m := 0
var _node_w := 0
## De onde cada um partiu, e quanto dura a mistura.
var _was: Array = []
var _was_s := BLEND_S
var _was_t := 0.0
## Quanto a respiração e os empurrões aparecem: pouco durante um caminho, inteiros na posição parada.
var _life := 1.0
## Posições por onde a dupla passou há pouco: a próxima troca vai para outro lugar.
var _seen: Array[int] = []
## A finalização de agora é gravada.
var _seized := false
const CHOKES: Array[String] = ["mata_leao", "neck_crank_c", "neck_crank_l", "guilhotina_b", "guilhotina_t", "darce", "darce_s", "anaconda", "frontal", "katagatame", "norte_sul", "ezekiel_t"]
## Para fotos e testes: toca sempre esta queda.
var pin_throw := ""
## Lances em que ninguém manda na posição: os dois se ajeitam.
const QUIET: Array[String] = ["", "pausa", "estudo", "move"]
## Segundos da gravação por segundo de luta: a queda de quem entra para valer, a troca de pegada sem pressa e o limite de
## quem tem pressa.
const COMMIT := 1.25
const STROLL := 0.85
const FASTEST := 2.1
## O mais que um lance de queda pode durar: assistindo e no controle, em que o próximo golpe do jogador espera por ele
## (`FightPilot.FALL`, que tem de ser o mesmo tempo).
const LONGEST := 2.5
const LONGEST_DIRECT := 2.1


func clear() -> void:
	super()
	_drop_flow()


func _drop_flow() -> void:
	_take = null
	_solid.guide.clear()
	_still = PackedVector3Array()
	_was.clear()
	_node = -1
	_seen.clear()
	_seized = false
	_since = INF
	_heft.clear()


## As poses gravadas são chaves ligadas por linhas: o corpo chegava à lona a três metros por segundo e parava num quadro. Cada junta
## segue o caminho por uma mola que já sabe a velocidade dele. No meio do movimento ela não atrasa nada; quando o caminho freia de
## repente a junta ainda anda um palmo e volta, o tronco menos do que a cabeça e os pés.
const TRUNK_W := 15.0
const MIDDLE_W := 12.5
const TIP_W := 10.5
const DAMP := 0.80
## Em metros: abaixo daqui a junta está deitada na lona e não desce mais. E o salto em que o caminho é outro, e não o mesmo andando.
const LYING := 0.17
const ANOTHER := 0.30

var _heft := PackedVector3Array()
var _heft_v := PackedVector3Array()
var _heft_was := PackedVector3Array()
var _heft_dt := 0.0


func _weighed(raw: PackedVector3Array) -> PackedVector3Array:
	var dt := minf(_heft_dt, 0.05)
	_heft_dt = 0.0
	if _heft.size() != raw.size() or _heft_was[Clips.HIP].distance_to(raw[Clips.HIP]) > ANOTHER or _heft_was[J + Clips.HIP].distance_to(raw[J + Clips.HIP]) > ANOTHER:
		_heft = raw.duplicate()
		_heft_was = raw.duplicate()
		_heft_v.resize(raw.size())
		_heft_v.fill(Vector3.ZERO)
		if dt <= 0.0:
			return raw
	if dt <= 0.0:
		return _heft.duplicate()
	for who in 2:
		for j in J:
			if j < Clips.ANKLE:
				continue
			var n := who * J + j
			var w := TRUNK_W
			if j in [Clips.ANKLE, Clips.ANKLE + 1, Clips.WRIST, Clips.WRIST + 1, Clips.HEAD]:
				w = TIP_W
			elif j in [Clips.KNEE, Clips.KNEE + 1, Clips.ELBOW, Clips.ELBOW + 1]:
				w = MIDDLE_W
			var go := (raw[n] - _heft_was[n]) / dt
			var x := _heft[n]
			var v := _heft_v[n]
			# A conta exata da mola para este passo: não treme com o quadro lento do celular.
			var off := x - _heft_was[n]
			var rel := v - go
			var wd := w * sqrt(1.0 - DAMP * DAMP)
			var fade := exp(-DAMP * w * dt)
			var b := (rel + off * DAMP * w) / wd
			var now := (off * cos(wd * dt) + b * sin(wd * dt)) * fade
			rel = (rel * cos(wd * dt) - (off * w * w + rel * DAMP * w) / wd * sin(wd * dt)) * fade
			x = raw[n] + now
			v = go + rel
			if x.y < raw[n].y and raw[n].y < LYING:
				x.y = raw[n].y
				v.y = maxf(v.y, go.y)
			_heft[n] = x
			_heft_v[n] = v
		for s in 2:
			# O pé é uma peça só: calcanhar e ponta vão com o tornozelo.
			var off := _heft[who * J + Clips.ANKLE + s] - raw[who * J + Clips.ANKLE + s]
			for j: int in [Clips.TOE, Clips.HEEL]:
				var n := who * J + j + s
				_heft[n] = raw[n] + Vector3(off.x, maxf(off.y, -maxf(0.0, raw[n].y)), off.z)
	_heft_was = raw.duplicate()
	return _heft.duplicate()


## A dupla está numa pose da gravação, andando ou parada.
func flowing() -> bool:
	return _take != null or not _still.is_empty()


## Uma gravação está tocando.
func playing() -> bool:
	return _take != null


func _scale() -> float:
	var all := 0.0
	for m: Build in _build:
		all += (m.leg[0] + m.leg[1] + FLAT_FOOT * m.u + m.trunk) / (TALL + SPINE)
	return all * 0.5


func _takes_over(brain: FightStage2D, figs: Array, type: String, p: float) -> bool:
	var act := brain._act
	if type in LANDING and brain._act_n != _take_act and p < 0.45 and bool((act.get("b", {}) as Dictionary).get("ok", type != "queda")):
		_take_act = brain._act_n
		_start_throw(brain, figs, type, act)
	return _take != null and _take_act == brain._act_n


## Escolhe a queda e põe a gravação em cima dos dois, que estão em pé.
func _start_throw(brain: FightStage2D, figs: Array, type: String, act: Dictionary) -> void:
	_drop_flow()
	if not Clips.ready():
		return
	var a := clampi(int(act.get("side", 0)), 0, 1)
	var seen: Array = []
	for i in 2:
		var last: Array = figs[i].get("spots", [])
		if last.size() != 3:
			return
		seen.append(last[0])
	var b: Dictionary = act.get("b", {})
	var td := String({"mat_return": "mat_return", "puxa_guarda": "puxar_guarda"}.get(type, b.get("td", "")))
	var g := String(brain.st.get("g", "guarda"))
	var gap: Vector3 = (seen[1 - a] as PackedVector3Array)[HIP] - (seen[a] as PackedVector3Array)[HIP]
	gap.y = 0.0
	var k := _scale()
	var list := _any_throw(td)
	if pin_throw != "":
		list = [Clips.named(pin_throw)]
	if list.is_empty():
		return
	# Cada queda tem o tempo dela: o lance dura o que a gravação pede, dentro do que a luta pode esperar.
	var hurry := maxf(brain.time_scale / AppSettings.FIGHT_MOTION[0], 1.0)
	var natural := COMMIT * hurry
	var most := (LONGEST_DIRECT if brain.direct_side() >= 0 else LONGEST / hurry) * LANDS
	var best := INF
	var hit := 1.0
	for n in list.size():
		var spec: Dictionary = list[n]
		for mirror: bool in [false, true]:
			var take := Clips.throw_of(spec, mirror)
			var from := _already_low(take, (seen[a] as PackedVector3Array)[HIP].y / k)
			var first := take.at(from)
			var far := gap.length() - _hips_apart(first) * k
			var lead := clampf((far / CLOSE_V - (take.grab - from) * 0.5) / hurry, 0.0, 0.35)
			var whole := take.secs(from, take.mat, natural)
			var down := minf(lead + whole, most)
			var rate := natural * maxf(1.0, whole / maxf(0.2, down - lead))
			var cost := (rate / natural - 1.0) * 1.1 + brain._hash01(brain._act_n * 3 + n, 19) * 1.1 + _misfit(first, seen, a, gap, k) * 0.25
			if g not in (spec.para as Array):
				cost += 0.7
			if cost < best:
				best = cost
				_take = take
				_take_from = from
				_lead = lead
				_rate = rate
				hit = down
	act.dur = hit / LANDS * brain.time_scale
	_who = a
	_top = clampi(int(brain.st.get("top", a)), 0, 1)
	_g = g
	_hold_name = String(brain.st.get("hold", ""))
	_salt = brain._act_n
	_take_t = _take_from - _lead * _rate
	_force = maxf(1.0, _rate / natural)
	_tail = clampf(natural / maxf(_rate, 0.01), 0.6, 1.0) * _rate
	_settle_in(brain)
	var way := gap if gap.length() > 0.05 else Vector3.RIGHT
	var root: Vector3 = (seen[1 - a] as PackedVector3Array)[HIP]
	_spot = Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)).scaled(Vector3.ONE * k), Vector3(root.x, 0.0, root.z))
	_was = [_carried(seen[0]), _carried(seen[1])]
	_was_t = 0.0
	_was_s = BLEND_S + _lead + minf(take_reach(), 0.22)
	_shot = type == "queda" and String(brain._prev.get("pos", "solto")) == "solto"
	_key = ""
	_fin = {}
	_now = [null, null]
	_from = [null, null]
	_last = [null, null]
	_ease = [null, null]
	_u = 1.0
	_pick = 0
	_hold = lerpf(0.3, 0.9, brain._hash01(_salt, 43))
	_life = 0.35
	_shell = Vector2.ZERO
	_act_n = brain._act_n


## A queda para onde a gravação para. Se a luta seguiu em outra posição, os dois continuam o movimento até ela: quem caiu
## repõe a guarda ou quem derrubou já passa.
func _settle_in(brain: FightStage2D) -> void:
	if _take.node < 0 or _on_spot(_take.node, _take.swap):
		return
	var path := Clips.route(_take.node, _take.swap, _goal_of(_g, _hold_name, _top), 0.4 * brain._hash01(_salt, 47), 3.4)
	if not path.is_empty():
		Clips.join(_take, Clips.walk(path, _take.mirror, _take.swap))


## O nó é mesmo a posição em que a luta está.
func _on_spot(node: int, swap: int) -> bool:
	if node < 0 or _above(swap) != _top:
		return false
	var spot := Clips.spot(node)
	return String(spot[Clips.N_CLASS]) == _g and String(spot[Clips.N_HOLD]) in ([_hold_name, "-"] if _hold_name == "" else [_hold_name])


## Custo de parar em cada nó para quem procura a posição `g` com `top` por cima. `hits`: só onde dá para bater.
func _goal_of(g: String, hold: String, top: int, hits := false) -> Callable:
	return func(node: int, w: int) -> float:
		var spot := Clips.spot(node)
		if String(spot[Clips.N_CLASS]) != g or _above(w) != top or hits and int(spot[Clips.N_HIT]) != 1:
			return -1.0
		if String(spot[Clips.N_HOLD]) == hold:
			return 0.0
		return 0.9 if hold == "" and String(spot[Clips.N_HOLD]) == "-" else -1.0


func take_reach() -> float:
	return maxf(0.0, _take.grab - _take_from) / maxf(_rate, 0.2) if _take != null else 0.0


## O primeiro instante em que o quadril de quem derruba já está tão baixo quanto o de quem vai entrar agora (`high`, em metros), sem
## passar da primeira pegada.
static func _already_low(take: Clips.Take, high: float) -> float:
	var last := maxf(take.grab * 0.9, take.mat * 0.22)
	var t := 0.0
	while t < last:
		var p := take.at(t)
		if (p[Clips.HIP].y + p[Clips.HIP + 1].y) * 0.5 <= high + 0.03:
			return t
		t += 0.03
	return 0.0 if high > TALL * 0.86 else last


static func _hips_apart(p: PackedVector3Array) -> float:
	var d := (p[J + Clips.HIP] + p[J + Clips.HIP + 1] - p[Clips.HIP] - p[Clips.HIP + 1]) * 0.5
	return Vector2(d.x, d.z).length()


## Quanto a primeira pose da gravação difere da pose em que os dois estão, só pelos pés: quem está com o pé direito na
## frente entra com a queda desse lado.
func _misfit(first: PackedVector3Array, seen: Array, a: int, gap: Vector3, k: float) -> float:
	var spin := Basis(Vector3.UP, atan2(-gap.z, gap.x))
	var off := 0.0
	for who in 2:
		var i := a if who == 0 else 1 - a
		var p: PackedVector3Array = seen[i]
		var root := (first[who * J + Clips.HIP] + first[who * J + Clips.HIP + 1]) * 0.5
		for s in 2:
			var want := spin * ((first[who * J + Clips.ANKLE + s] - root) * k)
			var have := p[AN + s] - p[HIP]
			off += Vector2(want.x - have.x, want.z - have.z).length()
	return off


## Sem queda com esse nome para essa posição: a técnica vale mais que a posição, e uma parecida vale mais que nenhuma.
const KIN := {"duas_pernas": ["baiana", "single"], "baiana": ["duas_pernas"], "single": ["single_baixa", "duas_pernas"], "single_baixa": ["ankle_pick", "single"],
	"ankle_pick": ["single_baixa", "single"], "levantamento": ["baiana", "suplex"], "corpo": ["trip", "pegada_cinto"], "trip": ["corpo", "harai"],
	"suplex": ["levantamento", "pegada_cinto"], "quadril": ["harai", "seoi"], "uchi_mata": ["harai", "quadril"], "seoi": ["quadril", "harai"],
	"harai": ["quadril", "uchi_mata"], "pegada_cinto": ["corpo", "suplex"], "mat_return": ["suplex", "corpo"], "puxar_guarda": []}


func _any_throw(td: String) -> Array:
	var names: Array = [td]
	names.append_array(KIN.get(td, ["duas_pernas", "single", "trip"]))
	for name: String in names:
		var list := Clips.throws(name)
		if not list.is_empty():
			return list
	return []


func _drift(dt: float, type: String) -> void:
	_heft_dt += dt
	if not flowing():
		_heft.clear()
		super(dt, type)
		return
	_u = minf(1.0, _u + dt / _span)
	_was_t += dt
	_life = move_toward(_life, 1.0 if _take == null else 0.35, dt * 1.6)
	if _take != null:
		var rate := _rate if _take_t < _take.mat else _tail
		_take_t += dt * (rate if _take_t < _take_from else _take.pace(_take_t, rate / _force) * _force if _take_t < _take.mat else _take.pace(_take_t, rate))
		if _take_act == _act_n:
			_since = (_take_t - _take.mat) / maxf(rate, 0.1)
		if _take_t >= _take.length():
			_rest_here()
	elif is_finite(_since):
		_since += dt
	if _take == null and _u >= 1.0:
		_hold -= dt
		if not _walled and type in QUIET:
			# Parados, os dois voltam devagar para onde a transmissão os espera.
			var away := (_flat - _at) * Vector3(1, 0, 1)
			_spot.origin += away.limit_length(0.22 * dt) if away.length() > 2.0 else Vector3.ZERO


## O caminho acabou: a última pose vira a postura de descanso.
func _rest_here() -> void:
	_still = _take.frames[_take.frames.size() - 1]
	_node = _take.node
	_node_m = _take.mirror
	_node_w = _take.swap
	_take = null
	if _node >= 0:
		_seen.append(_node)
		if _seen.size() > 5:
			_seen.pop_front()


func _aim(sheet: Dictionary, nudge: Array) -> Array:
	if not flowing():
		return super(sheet, nudge)
	var raw := _weighed(_take.at(maxf(_take_t, _take_from)) if _take != null else _still)
	var out := _cast(raw, nudge)
	if not _was.is_empty():
		var w := _was_t / _was_s
		_solid.guide.clear()
		if w >= 1.0:
			_was.clear()
		else:
			for i in 2:
				if i == _who and _shot:
					out[i] = (_was[i] as Stance).lunge(out[i], w, _build[i].u)
				else:
					out[i] = (_was[i] as Stance).toward(out[i], w, _build[i].u)
	_catch_self(out)
	_track(out)
	if _seized:
		_squeeze(out)
	return out


## Quem derruba cai por cima com peso: uma das mãos vai à lona ao lado do outro, e é ela que segura o tombo.
var _palm_down := -1
## Segundos desde que as costas do outro bateram na lona, negativos antes disso.
var _since := INF


func _catch_self(out: Array) -> void:
	var load := smoothstep(-0.20, -0.03, _since) * (1.0 - smoothstep(0.24, 0.55, _since))
	if load <= 0.0:
		_palm_down = -1
		return
	var b: Stance = out[_top]
	var m := _build[_top]
	var p := _trunk(_top, b)
	# O joelho mais baixo termina de chegar ao chão, e a bacia desce o que faltar para isso.
	var k := 0 if (p[HP] + b.knee[0]).y < (p[HP + 1] + b.knee[1]).y else 1
	var high := (p[HP + k] + b.knee[k]).y
	if high < 1.1 * m.u:
		var fall := clampf(high - m.kneecap + 0.10 * m.u, 0.0, 0.40 * m.u) * load
		b.hip.y -= fall
		b.foot[k].y = maxf(b.foot[k].y - fall, 0.0)
		p = _trunk(_top, b)
	var foe := _trunk(1 - _top, out[1 - _top])
	var flat := Vector3(1, 0, 1)
	var side: Array[Vector3] = []
	for s in 2:
		var near := Geometry3D.get_closest_point_to_segment(p[SH + s] * flat, foe[HIP] * flat, foe[HEAD] * flat)
		var off := p[SH + s] * flat - near
		side.append(off if off.length() > 0.1 * m.u else (p[SH + s] - p[SH + 1 - s]) * flat * 0.2)
	if _palm_down < 0:
		# A que já está mais baixa e mais para fora do outro corpo.
		var cost := [0.0, 0.0]
		for s in 2:
			cost[s] = (b.hand[s].y - 0.6 * side[s].length()) / m.u
		_palm_down = 0 if float(cost[0]) < float(cost[1]) else 1
	var s := _palm_down
	var from := p[SH + s]
	var spot := from * flat + side[s].normalized() * maxf(0.10 * m.u, 1.05 * m.u - side[s].length()) + Vector3.UP * 0.16 * m.u
	var arm := (m.arm[0] + m.arm[1]) * 0.97
	var drop := from.y - spot.y
	# Ainda alto demais para a mão chegar: ela desce na direção da lona e encosta quando o ombro deixar.
	var room := sqrt(maxf(0.0, arm * arm - drop * drop))
	var run := (spot - from) * flat
	spot = from * flat + run.limit_length(room) + Vector3.UP * maxf(spot.y, from.y - arm)
	b.hand[s] = b.hand[s].lerp(spot, load)
	b.elbow[s] = b.elbow[s].lerp((b.hand[s] - from) * 0.5 + side[s].normalized() * 0.35 * m.u, load)
	b.open[s] = lerpf(b.open[s], 0.95, load)


## A separação dos corpos ergue quem está por cima. O joelho e a mão de apoio dele descem de volta para a lona.
func _replant(bodies: Array) -> void:
	# Só na chegada à lona: depois quem encaixa as pernas é a posição.
	var near := smoothstep(-0.30, -0.15, _since) * (1.0 - smoothstep(0.45, 0.80, _since))
	if not flowing() or near <= 0.0:
		return
	for i in 2:
		var b: Stance = bodies[i]
		var m := _build[i]
		var p: PackedVector3Array = shown[i]
		for s in 2:
			var high := p[KN + s].y - m.kneecap
			var load := near * b.kneel[s] * (1.0 - smoothstep(0.5, 1.1, high / m.u))
			if high <= 0.0 or load <= 0.0 or p[HP + s].y > m.kneecap + m.leg[0]:
				continue
			var knee := _on_mat(p[HP + s], p[KN + s], m.leg[0], p[KN + s].y - high * load)
			var ankle := _on_mat(knee, p[AN + s] + knee - p[KN + s], m.leg[1], maxf(0.105 * m.u, p[AN + s].y - high * load))
			p[TO + s] = _on_mat(ankle, p[TO + s] + ankle - p[AN + s], 0.55 * m.u, maxf(0.0, p[TO + s].y - high * load))
			p[KN + s] = knee
			p[AN + s] = ankle
		if i == _top and _palm_down >= 0:
			var s := _palm_down
			var load := smoothstep(-0.10, 0.0, _since) * (1.0 - smoothstep(0.20, 0.45, _since))
			var low := 0.16 * m.u
			if load > 0.0 and p[WR + s].y > low and p[WR + s].y < 1.2 * m.u:
				var spot := p[WR + s]
				spot.y = lerpf(spot.y, low, load)
				var got := _bend(p[SH + s], spot, (p[EL + s] - (p[SH + s] + p[WR + s]) * 0.5) + (spot - p[SH + s]) * 0.5, m.arm[0], m.arm[1], LooseBody.RADIUS[EL] * m.u)
				p[EL + s] = got[0]
				p[WR + s] = got[1]
		shown[i] = p


## Onde a dupla está e para que lado: o quadril e a cabeça de quem está por baixo. É por aqui que a pose da transmissão
## encontra os corpos quando alguém levanta.
func _track(bodies: Array) -> void:
	var low := 1 - _top
	var p := _trunk(low, bodies[low])
	var line := (p[NECK] - p[HIP]) * Vector3(1, 0, 1)
	_at = p[HIP] * Vector3(1, 0, 1)
	if line.length() > 0.45 * _build[low].trunk:
		_yaw = atan2(-line.z, line.x)
	var side := ((bodies[_top] as Stance).hip - p[HIP]).dot(Basis(Vector3.UP, _yaw).z)
	if absf(side) > 0.25 * _build[low].u:
		_flip = (side < 0.0) != (_g == "meia" and _key == "")


## Os dois corpos da gravação no tamanho dos atletas. Primeiro o tronco e a cabeça de cada um, depois as pernas, e por
## último as mãos: o que encosta no outro vai para o mesmo lugar do corpo dele, mesmo que ele seja maior ou mais curto.
func _cast(raw: PackedVector3Array, nudge: Array) -> Array:
	var k := _spot.basis.get_scale().x
	var turn := Basis(Vector3.UP, _yaw)
	var out: Array = [Stance.new(), Stance.new()]
	var src: Array = [PackedVector3Array(), PackedVector3Array()]
	var pts: Array = [PackedVector3Array(), PackedVector3Array()]
	var calm := _life
	for i in 2:
		var who := 0 if i == _who else 1
		var q := PackedVector3Array()
		q.resize(J)
		for j in J:
			q[j] = _spot * raw[who * J + j]
		src[i] = q
		var b: Stance = out[i]
		var m := _build[i]
		var n: Array = nudge[i]
		var hips := (q[Clips.HIP] + q[Clips.HIP + 1]) * 0.5
		var pel := LooseBody._basis(q[Clips.CORE] - hips, q[Clips.HIP] - q[Clips.HIP + 1])
		var che := LooseBody._basis(q[Clips.NECK] - q[Clips.CORE], q[Clips.SHOULDER] - q[Clips.SHOULDER + 1])
		var sway := (n[1] as Vector3) * calm
		var loin := Biomech.loin(pel, che)
		pel = loin[0]
		che = loin[1]
		che = Basis(che.y, sway.x) * Basis(che.x, sway.y) * Basis(che.z, sway.z) * che
		pel = Basis(pel.y, sway.x * 0.5) * Basis(pel.z, sway.z * 0.4) * pel
		b.pel = pel.orthonormalized().get_rotation_quaternion()
		b.che = che.orthonormalized().get_rotation_quaternion()
		b.hip = hips
		b.head = _frame(che.x, q[Clips.HEAD] - q[Clips.NECK]).get_rotation_quaternion()
		# O tronco do jogo é um pouco mais comprido ou mais curto que o da gravação: a diferença se divide entre a bacia e os ombros.
		var mine := _trunk(i, b)
		var miss := (q[Clips.SHOULDER] + q[Clips.SHOULDER + 1] - mine[SH] - mine[SH + 1]) * 0.5
		b.hip += miss.limit_length(0.5 * m.u) * 0.5 + turn * (n[0] as Vector3) * calm
		b.hip.y = maxf(b.hip.y, LooseBody.RADIUS[HIP] * m.u)
	_solid.guide = [_plain(src[0]), _plain(src[1])]
	_open(out)
	for i in 2:
		pts[i] = _trunk(i, out[i])
	for i in 2:
		_face(i, out[i], pts, nudge[i][2] as Vector3)
		pts[i] = _trunk(i, out[i])
	# Primeiro os quatro membros de cada um, soltos; depois os pés e por último as mãos vão para o lugar certo do corpo do outro.
	for pass_n in 2:
		for legs: bool in ([false, true] if pass_n == 0 else [true, false]):
			for i in 2:
				var b: Stance = out[i]
				for s in 2:
					if legs:
						_foot(i, s, b, src, pts, pass_n == 1)
						pts[i] = _leg(i, s, b, pts[i])
					else:
						_hand(i, s, b, src, pts, pass_n == 1, float(nudge[i][3][s]) * calm)
						pts[i] = _arm(i, s, b, pts[i])
	_rest_on_mat(out, pts)
	return out


## Ninguém boia: nos corpos destes atletas a dupla gravada podia ficar um palmo acima da lona. Os dois descem juntos até o
## ponto mais baixo encostar, sem mudar quem encosta em quem.
func _rest_on_mat(out: Array, pts: Array) -> void:
	var air := INF
	for i in 2:
		for j in LooseBody.COUNT:
			air = minf(air, (pts[i] as PackedVector3Array)[j].y - LooseBody.RADIUS[j] * _build[i].u)
	if air <= 0.0:
		return
	for i in 2:
		var b: Stance = out[i]
		b.hip.y -= air
		for s in 2:
			b.hand[s].y -= air
			b.foot[s].y -= air


## Dois peitos da grossura destes atletas onde a gravação tinha dois corpos finos: um abre espaço para o outro, para o lado
## que a gravação diz, antes de as pernas e os braços procurarem onde encostar.
const CHESTS: Array[int] = [0, 1, 17, 18, 19, 16]


func _open(out: Array) -> void:
	var u := PackedFloat32Array([_build[0].u, _build[1].u])
	var side := {}
	var wide: Array = []
	for i in 2:
		var b: Stance = out[i]
		wide.append(Solid.barrel(_solid.guide[i], u[i], [Basis(b.pel).y, Basis(b.che).y]))
	for turn in 4:
		var full: Array = []
		for i in 2:
			var b: Stance = out[i]
			full.append(Solid.barrel(_trunk(i, b), u[i], [Basis(b.pel).y, Basis(b.che).y]))
		var push := Vector3.ZERO
		var worst := 0.0
		for m in CHESTS:
			var ca: Vector2i = Solid.CAPS[m]
			for n in CHESTS:
				var cb: Vector2i = Solid.CAPS[n]
				var near := Geometry3D.get_closest_points_between_segments(full[0][ca.x], full[0][ca.y], full[1][cb.x], full[1][cb.y])
				var need: float = lerpf(_solid.girth[0][m].x, _solid.girth[0][m].y, Solid._along(near[0], full[0][ca.x], full[0][ca.y])) * u[0]
				need += lerpf(_solid.girth[1][n].x, _solid.girth[1][n].y, Solid._along(near[1], full[1][cb.x], full[1][cb.y])) * u[1]
				need -= Solid.FLESH * (u[0] + u[1])
				var off := near[0] - near[1]
				if off.length() > need * 1.2:
					continue
				var at := m * Solid.PARTS + n
				if not side.has(at):
					var one := Geometry3D.get_closest_points_between_segments(wide[0][ca.x], wide[0][ca.y], wide[1][cb.x], wide[1][cb.y])
					side[at] = one[0] - one[1]
				var plain: Vector3 = side[at]
				var dir := plain.normalized() if plain.length() > 0.15 * need else off.normalized()
				var deep := need - off.dot(dir)
				if deep > 0.0:
					push += dir * deep * deep
					worst = maxf(worst, deep)
		if worst < 0.03 * u[0] or push.is_zero_approx():
			break
		push = push.normalized() * worst * 0.85
		# Quem já está na lona não desce: o de cima sobe por ele.
		var by: Array[Vector3] = [push * 0.5, push * -0.5]
		for i in 2:
			var short := by[i].y + (out[i] as Stance).hip.y - LooseBody.RADIUS[HIP] * u[i]
			if by[i].y < 0.0 and short < 0.0:
				var back := minf(-short, -by[i].y)
				by[i].y += back
				by[1 - i].y += back
		for i in 2:
			(out[i] as Stance).hip += by[i]


## As juntas da gravação na ordem dos pontos do corpo do jogo.
static func _plain(q: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([(q[Clips.HIP] + q[Clips.HIP + 1]) * 0.5, q[Clips.NECK], q[Clips.HEAD]])
	for j: int in [Clips.SHOULDER, Clips.ELBOW, Clips.WRIST, Clips.HIP, Clips.KNEE, Clips.ANKLE, Clips.TOE]:
		out.append(q[j])
		out.append(q[j + 1])
	return out


## O rosto: a frente do peito, virada para o rosto do outro até onde o pescoço deixa.
func _face(i: int, b: Stance, pts: Array, sway: Vector3) -> void:
	var che := Basis(b.che)
	var crown := Basis(b.head).y
	var mine: PackedVector3Array = pts[i]
	var foe: PackedVector3Array = pts[1 - i]
	var eye := foe[HEAD] - mine[HEAD]
	var front := che.x
	if eye.length() > 0.9 * _build[i].u:
		eye = eye.normalized()
		front = (front + eye * 0.9 * smoothstep(-0.35, 0.55, eye.dot(che.x))).normalized()
	var skull := _frame(front, crown)
	b.head = (Basis(skull.y, sway.x) * Basis(skull.z, sway.z) * skull).orthonormalized().get_rotation_quaternion()


## Do quadril ao joelho (ou do ombro ao cotovelo) na perna que vai de `o` a `e`: dobra para o mesmo lado da gravação, que ia
## de `a` a `c` passando por `mid`. Quase esticada lá, quem diz o lado é a anatomia (`rest`).
static func _crook(a: Vector3, mid: Vector3, c: Vector3, o: Vector3, e: Vector3, rest: Vector3) -> Vector3:
	var from := (c - a).normalized()
	var to := (e - o).normalized()
	if from.is_zero_approx() or to.is_zero_approx() or from.dot(to) < -0.99:
		return mid - a
	return (Quaternion(from, to) if from.dot(to) < 0.99999 else Quaternion.IDENTITY) * (mid - a) + rest.slide(to)


func _foot(i: int, s: int, b: Stance, src: Array, pts: Array, touch_on: bool) -> void:
	var q: PackedVector3Array = src[i]
	var m := _build[i]
	var k := _spot.basis.get_scale().x
	var heel := q[Clips.HEEL + s]
	var ankle := q[Clips.ANKLE + s]
	var fore := (q[Clips.TOE + s] - heel).normalized()
	var up := (ankle - heel).slide(fore).normalized()
	var at := ankle - up * SOLE * k
	var knee := q[Clips.KNEE + s]
	if touch_on:
		at += _pull(at, i, src, pts, 0.9)
		knee += _pull(knee, i, src, pts, 0.6)
	var hip: Vector3 = pts[i][HP + s]
	b.foot[s] = at
	b.toe[s] = fore * cos(TOE_DOWN) - up * sin(TOE_DOWN)
	# De joelho: a rótula é o ponto mais baixo da perna e está na lona.
	var bend := (knee - (hip + at) * 0.5).normalized()
	b.kneel[s] = smoothstep(0.125, 0.075, knee.y / k) * smoothstep(0.10, 0.45, -bend.y)
	b.knee[s] = _crook(q[Clips.HIP + s], q[Clips.KNEE + s], ankle, hip, at, Basis(b.pel).x * 0.05 * k).lerp(knee - hip, b.kneel[s])


func _hand(i: int, s: int, b: Stance, src: Array, pts: Array, touch_on: bool, off: float) -> void:
	var q: PackedVector3Array = src[i]
	var m := _build[i]
	var k := _spot.basis.get_scale().x
	var wrist := q[Clips.WRIST + s]
	var mine: PackedVector3Array = pts[i]
	var near := _near(wrist, src[1 - i])
	var load := 1.0 - smoothstep(GRIP_NEAR * m.u, GRIP_FAR * m.u, near)
	if touch_on:
		wrist += _pull(wrist, i, src, pts, 1.0)
	var shoulder := mine[SH + s]
	var che := Basis(b.che)
	b.hand[s] = wrist
	b.elbow[s] = _crook(q[Clips.SHOULDER + s], q[Clips.ELBOW + s], q[Clips.WRIST + s], shoulder, wrist, (che.z * (0.4 if s == 0 else -0.4) - che.y * 0.7 - che.x * 0.3) * 0.03 * k)
	var floor_k := 1.0 - smoothstep(0.25, 0.5, wrist.y / m.u)
	b.open[s] = lerpf(lerpf(0.5, 0.34, load), 0.9, floor_k)
	if off > 0.0:
		b.hand[s] += (Vector3.UP * 0.22 + Basis(b.che) * Vector3(0.0, -0.10, 0.08 if s == 0 else -0.08)) * off * m.u
		b.open[s] = lerpf(b.open[s], 0.8, off * 0.7)


## Os pares (junta da gravação, ponto do corpo do jogo) que servem de referência no corpo do outro.
const PAIRS: Array[Vector2i] = [Vector2i(Clips.HIP, HP), Vector2i(Clips.HIP + 1, HP + 1), Vector2i(Clips.KNEE, KN), Vector2i(Clips.KNEE + 1, KN + 1),
	Vector2i(Clips.SHOULDER, SH), Vector2i(Clips.SHOULDER + 1, SH + 1), Vector2i(Clips.NECK, NECK), Vector2i(Clips.HEAD, HEAD),
	Vector2i(Clips.ELBOW, EL), Vector2i(Clips.ELBOW + 1, EL + 1), Vector2i(Clips.WRIST, WR), Vector2i(Clips.WRIST + 1, WR + 1),
	Vector2i(Clips.ANKLE, AN), Vector2i(Clips.ANKLE + 1, AN + 1)]
const SPANS: Array[Vector2i] = [Vector2i(0, 2), Vector2i(1, 3), Vector2i(2, 12), Vector2i(3, 13), Vector2i(4, 8), Vector2i(5, 9), Vector2i(8, 10), Vector2i(9, 11),
	Vector2i(0, 4), Vector2i(1, 5), Vector2i(0, 1), Vector2i(4, 5), Vector2i(6, 7)]


static func _near(at: Vector3, foe: PackedVector3Array) -> float:
	var out := INF
	for span in SPANS:
		var p := Geometry3D.get_closest_point_to_segment(at, foe[PAIRS[span.x].x], foe[PAIRS[span.y].x])
		out = minf(out, p.distance_to(at))
	return out


## Quanto uma mão (ou um pé) precisa andar para encostar no mesmo lugar do corpo do outro em que encostava na gravação.
func _pull(at: Vector3, i: int, src: Array, pts: Array, most: float) -> Vector3:
	var foe: PackedVector3Array = src[1 - i]
	var now: PackedVector3Array = pts[1 - i]
	var u := _build[i].u
	var sum := Vector3.ZERO
	var all := 0.0
	var near := INF
	for span in SPANS:
		var a := PAIRS[span.x]
		var b := PAIRS[span.y]
		var p := Geometry3D.get_closest_point_to_segment(at, foe[a.x], foe[b.x])
		var d := p.distance_to(at)
		near = minf(near, d)
		var along := foe[a.x].distance_to(p) / maxf(foe[a.x].distance_to(foe[b.x]), 0.0001)
		var w := 1.0 / pow(d * d + 0.02 * u * u, 2.0)
		sum += (now[a.y].lerp(now[b.y], along) - p) * w
		all += w
	if all <= 0.0:
		return Vector3.ZERO
	return sum / all * most * (1.0 - smoothstep(GRIP_NEAR * u, GRIP_FAR * u, near))


## Em pé e na queda a sola pousa inteira, e a perna que não alcança levanta o calcanhar.
func _leg(i: int, s: int, b: Stance, p: PackedVector3Array) -> PackedVector3Array:
	if not flowing() or b.kneel[s] > 0.0:
		return super(i, s, b, p)
	return _stand_leg(i, s, b, p, FLAT_FOOT)


func _go(pick: int, span: float, brain: FightStage2D) -> void:
	var afar := flowing() and _now[0] != null
	if afar:
		# Quanto mais longe a ficha está da pose de agora, mais tempo a troca leva.
		span = maxf(span, clampf(0.16 + 0.34 * _land_on(pick) / _build[_top].u, 0.5, 0.9))
	_drop_flow()
	super(pick, span, brain)
	_from_afar = afar


## Da gravação para as fichas: o quadro da ficha gira e espelha até a postura ficar o mais perto possível de onde os dois
## já estão.
func _land_on(pick: int) -> float:
	_track(_now)
	var list: Array = Positions.V.get(_g, [])
	if list.is_empty():
		return 0.0
	var at := _nearest(list[pick % list.size()] if _key == "" else _fin[_stage])
	_yaw = at[1]
	_flip = at[2]
	return float(at[0]) / 14.0


## As finalizações também são gravadas: os dois vão por transições de verdade até a pegada encaixada e, de lá, ela aperta. As
## fichas de `mat_fins.gd` ficam para as que a gravação não tem e para quem está sentado na tela.
func _grip(brain: FightStage2D, held: String, type: String, p: float, dt: float) -> void:
	if held == "":
		if _seized:
			_seized = false
			_key = ""
			_fin = {}
			_taut = 0.0
			_tap = -1.0
			_hold = 0.0
			return
	elif held != _key:
		_seized = not _walled and pinned < 0 and not brain._ended and _seize(brain, held, type)
	if _seized:
		_act_n = brain._act_n
		_tighten(brain, type, p, dt, _take == null)
		return
	super(brain, held, type, p, dt)


## Vai da posição de agora até a finalização `held` já encaixada.
func _seize(brain: FightStage2D, held: String, type: String) -> bool:
	var locks := Clips.locks(held)
	if locks.is_empty() or not Clips.ready() or AppSettings.reduce_motion or not flowing() and not _enter():
		return false
	var from := _bound_for()
	var goal := func(node: int, w: int) -> float:
		for lock: Array in locks:
			# O corpo da fonte que faz o papel de quem está por cima na luta tem que ser o certo.
			if int(lock[0]) == node and (0 if _above(w) == _top else 1) == int(lock[1]):
				return 0.6 * brain._hash01(node, _salt % 97)
		return -1.0
	# Um caminho gravado comprido vale mais que ir direto para a pegada, que atravessa os corpos.
	var path := Clips.route(from[0], from[2], goal, 0.2, 7.5)
	if not path.is_empty():
		_play(Clips.walk(path, from[1], from[2]))
	elif float(goal.call(from[0], from[2])) < 0.0:
		var side := int(locks[0][1])
		if not _hop(PackedInt32Array([int(locks[0][0])]), _top if side == 0 else 1 - _top):
			return false
	_key = held
	_fin = Fins.sheet(held, _g)
	_prey = 1 - int(brain._sub.a)
	_stage = "lock"
	_u = 1.0
	_from = [null, null]
	_from_afar = false
	if _take != null:
		var span := float(brain._act.get("dur", 1.2)) / maxf(brain.time_scale, 0.2)
		_rate = clampf((_take.length() - _take_t) / maxf(0.35, span * (0.72 if type == "fin" else 0.9)), 0.9, FASTEST)
		_tail = _rate
	return true


## O braço de quem estrangula: o que está mais perto do pescoço do outro. Ali a carne cede.
func _choking() -> Vector2i:
	if not _seized or _take != null or _key not in CHOKES:
		return Vector2i(-1, -1)
	var a := 1 - _prey
	var mine: PackedVector3Array = shown[a]
	var neck: Vector3 = (shown[_prey] as PackedVector3Array)[NECK]
	var off: Array[float] = []
	for s in 2:
		off.append(Geometry3D.get_closest_point_to_segment(neck, mine[EL + s], mine[WR + s]).distance_to(neck))
	return Vector2i(a, 0 if off[0] < off[1] else 1)


## O aperto por cima da pegada gravada: o que a ficha soma ao tronco de cada um, as mãos que puxam e a batida.
func _squeeze(out: Array) -> void:
	var turn := Basis(Vector3.UP, _yaw)
	var pull: Dictionary = _fin.get("pull", {})
	for who: String in pull:
		var i := _top if who == "T" else 1 - _top
		var b: Stance = out[i]
		var more: Dictionary = pull[who]
		var hip: Vector3 = more.get("hip", Vector3.ZERO)
		b.hip += turn * Vector3(hip.x, hip.y, hip.z * _mirror()) * _taut * _build[i].u
		for part: String in ["pel", "che"]:
			var lean := float(more.get(part, 0.0)) * _taut
			if lean == 0.0:
				continue
			var body := Basis(b.pel if part == "pel" else b.che)
			var by := Quaternion(body.z, lean)
			if part == "pel":
				b.pel = by * b.pel
			else:
				b.che = by * b.che
				b.head = by * b.head
	var chest := _trunk(1 - _prey, out[1 - _prey])
	var hold: Stance = out[1 - _prey]
	for s in 2:
		# As mãos que seguram encolhem contra o próprio peito.
		hold.hand[s] += hold.hand[s].direction_to(chest[NECK]) * 0.10 * _taut * _build[1 - _prey].u
		hold.open[s] = lerpf(hold.open[s], 0.0, 0.6 * _taut)
	if _tap < 0.0:
		return
	var prey: Stance = out[_prey]
	var foe := _trunk(1 - _prey, hold)
	# Bate com a mão mais solta, no corpo do outro ou na lona, o que estiver mais perto.
	var best := INF
	var hand := 0
	var spot := Vector3.ZERO
	var mine := _trunk(_prey, prey)
	for s in 2:
		var grip := minf(prey.hand[s].distance_to(hold.hand[0]), prey.hand[s].distance_to(hold.hand[1]))
		for at: Vector3 in [foe[HIP].lerp(foe[NECK], 0.5), foe[SH], foe[SH + 1], foe[HP].lerp(hold.foot[0], 0.3), foe[HP + 1].lerp(hold.foot[1], 0.3), mine[SH + s] * Vector3(1, 0, 1) + Basis(prey.che).z * (0.9 if s == 0 else -0.9) * _build[_prey].u]:
			var cost := absf(at.distance_to(mine[SH + s]) - 1.5 * _build[_prey].u) - 0.6 * grip
			if cost < best:
				best = cost
				hand = s
				spot = at
	var skin := 0.0 if spot.y < 0.05 else 0.55 * _build[_prey].u
	var out_of := (mine[SH + hand] - spot).normalized()
	prey.hand[hand] = prey.hand[hand].lerp(spot + out_of * skin + (out_of + Vector3.UP) * FightStage2D._tap_distance(_tap) * 1.6, _tap_on)
	prey.open[hand] = lerpf(prey.open[hand], 0.9, _tap_on)


## Na pegada gravada quem está preso só esperneia com a perna que não está enroscada no outro.
func _suffer(bodies: Array, t: float) -> void:
	if not flowing():
		super(bodies, t)
		return
	var i := _prey
	var b := (bodies[i] as Stance).mixed(bodies[i], 1.0)
	var u := _build[i].u
	var foe: PackedVector3Array = shown[1 - i]
	var kick := (0.35 + 0.65 * _taut) * (1.0 - _limp) * lerpf(1.0, 0.4, _tap_on)
	if foe.size() > TO + 1 and _take == null:
		for s in 2:
			var near := INF
			for bone: Vector2i in [Vector2i(HIP, NECK), Vector2i(HP, KN), Vector2i(HP + 1, KN + 1), Vector2i(KN, AN), Vector2i(KN + 1, AN + 1), Vector2i(EL, WR), Vector2i(EL + 1, WR + 1)]:
				near = minf(near, Geometry3D.get_closest_point_to_segment(b.foot[s], foe[bone.x], foe[bone.y]).distance_to(b.foot[s]))
			var free := smoothstep(0.7 * u, 1.3 * u, near)
			var lift := pow(maxf(0.0, sin(t * 5.3 + 2.6 * float(s))), 2.0)
			b.foot[s] += Vector3(_wave(t * 1.7, 3.0 + s) * 0.24, 0.42 * lift, _wave(t * 1.4, 7.0 + s) * 0.12) * u * kick * free
	if _limp > 0.0:
		var p := _trunk(i, b)
		var che := Basis(b.che)
		for s in 2:
			var rest := p[SH + s] + (che.z * (1.0 if s == 0 else -1.0) * 0.8 - che.y * 1.5) * u
			rest.y = LooseBody.RADIUS[WR] * u
			b.hand[s] = b.hand[s].lerp(rest, _limp)
			b.open[s] = lerpf(b.open[s], 0.65, _limp)
	bodies[i] = b


## A ficha mais parecida com a pose de agora, para a finalização sair dela.
func _base_of(spec: Dictionary) -> int:
	if not flowing() or _now[0] == null:
		return super(spec)
	_track(_now)
	var list: Array = Positions.V[_g]
	var best := INF
	var out := 0
	for n in list.size():
		if (list[n] as Dictionary).has("near") or bool((list[n] as Dictionary).get("wall", false)):
			continue
		var off := float(_nearest(list[n])[0])
		if off < best:
			best = off
			out = n
	return out


## [distância, giro, espelho] com que a ficha fica mais perto de onde os dois estão.
func _nearest(sheet: Dictionary) -> Array:
	var still := [[Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector2.ZERO], [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector2.ZERO]]
	var base := [_yaw, _flip]
	var out := [INF, _yaw, _flip]
	for side: bool in [false, true]:
		for turn: float in ([0.0, PI] if _g == "costas" else [0.0]):
			_flip = side
			_yaw = wrapf(float(base[0]) + turn, -PI, PI)
			var pair := _place(sheet, still)
			var off := 0.0
			for i in 2:
				var one := _trunk(i, pair[i])
				var two := _trunk(i, _now[i])
				for n: int in [HIP, NECK, HEAD, SH, SH + 1, HP, HP + 1]:
					off += one[n].distance_to(two[n])
			if off < float(out[0]):
				out = [off, _yaw, _flip]
	_yaw = base[0]
	_flip = base[1]
	return out


func _change(brain: FightStage2D, state: Dictionary, type: String, act: Dictionary) -> void:
	var g := String(state.get("g", ""))
	var top := clampi(int(state.get("top", _top)), 0, 1)
	var hold := String(state.get("hold", ""))
	var fresh := brain._act_n != _act_n
	if String(state.get("pos", "")) != "chao" or pinned >= 0 or _key != "" or not Clips.ready() or AppSettings.reduce_motion:
		super(brain, state, type, act)
		return
	if _take != null and _take_act == brain._act_n:
		# A queda ainda está acontecendo.
		_act_n = brain._act_n
		_g = g
		_top = top
		_hold_name = hold
		return
	var moved := g != _g or top != _top or hold != _hold_name
	if _walled or brain._ended:
		super(brain, state, type, act)
		return
	if moved:
		var secs := float(act.get("dur", 0.75)) / maxf(brain.time_scale, 0.2) if fresh and (type in SHIFTS or type == "disputa") else 0.0
		if _walk_to(brain, g, hold, top, secs):
			_g = g
			_top = top
			_hold_name = hold
			_act_n = brain._act_n
			return
	elif fresh and type == "gnp" and int(act.get("side", -1)) == _top:
		if _rise_to_strike(brain):
			_act_n = brain._act_n
			return
	elif flowing():
		# A disputa e o golpe de baixo acontecem de onde os dois estão: o empurrão entra por cima da postura. Quem saiu de uma
		# finalização volta logo para a posição.
		if _take == null and (_hold <= 0.0 and type in QUIET or not _on_spot(_node, _node_w) and type != "gnp"):
			_stroll(brain)
		_act_n = brain._act_n
		return
	elif type in QUIET and _u >= 1.0 and _hold <= 0.0 and _enter():
		_act_n = brain._act_n
		_hold = lerpf(0.5, 1.4, brain._hash01(_beat + _salt, 61))
		_beat += 1
		return
	super(brain, state, type, act)


## Quem está por cima neste nó.
func _above(swap: int) -> int:
	return _who if swap == 0 else 1 - _who


## O nó em que o caminho de agora termina, com o espelho e a troca.
func _bound_for() -> Array:
	return [_take.node, _take.mirror, _take.swap] if _take != null else [_node, _node_m, _node_w]


## Vai da posição de agora até uma posição `g` (e variação `hold`) com `top` por cima, por transições de verdade. `secs`
## é o tempo do lance; zero deixa no ritmo natural.
func _walk_to(brain: FightStage2D, g: String, hold: String, top: int, secs: float) -> bool:
	if not flowing() and not _enter():
		return false
	var from := _bound_for()
	var path := Clips.route(from[0], from[2], _goal_of(g, hold, top), 0.5 * brain._hash01(brain._act_n, 47), 4.2)
	if path.is_empty():
		if top != _top or not _hop(Clips.nodes_of(g, hold), top):
			return false
	else:
		_play(Clips.walk(path, from[1], from[2]))
	var left := _take.length() - _take_t
	_rate = clampf(left / maxf(secs, 0.1), 0.8, FASTEST) if secs > 0.0 else clampf(left / 1.1, 1.0, 1.5)
	_tail = _rate
	_hold = lerpf(0.6, 1.6, brain._hash01(brain._act_n, 37))
	return true


## Direto para a mais parecida destas posições, quando não há transição que leve até ela.
func _hop(nodes: PackedInt32Array, top: int) -> bool:
	var from := _still if _take == null else _take.frames[_take.frames.size() - 1]
	var next := Clips.hop(from, nodes, 0 if top == _who else 1)
	if next == null:
		return false
	_play(next)
	return true


## Para bater, quem está por cima ergue o peito: a postura de soco mais perto da de agora. O golpe já sai no caminho.
func _rise_to_strike(brain: FightStage2D) -> bool:
	if not flowing() and not _enter():
		return false
	_hold = maxf(_hold, 0.9)
	var from := _bound_for()
	if Clips.strikes(from[0]) and _on_spot(from[0], from[2]):
		return true
	var path := Clips.route(from[0], from[2], _goal_of(_g, _hold_name, _top, true), 0.5 * brain._hash01(brain._act_n, 47), 2.2)
	if not path.is_empty():
		_play(Clips.walk(path, from[1], from[2]))
	else:
		var able := PackedInt32Array()
		for node in Clips.nodes_of(_g, _hold_name):
			if Clips.strikes(node):
				able.append(node)
		if able.is_empty():
			return true
		_hop(able, _top)
	_rate = clampf((_take.length() - _take_t) / 0.45, 1.0, 2.6)
	_tail = _rate
	return true


## Sem lance nenhum: uma troca de pegada ou de apoio para uma posição vizinha da mesma classe.
func _stroll(brain: FightStage2D) -> void:
	_beat += 1
	_hold = lerpf(0.35, 1.7, brain._hash01(_beat + _salt, 37)) * (1.0 + 0.6 * _tired(brain, _top))
	var lost := not _on_spot(_node, _node_w)
	var luck := brain._hash01(_beat + _salt, 13)
	var close := _goal_of(_g, _hold_name, _top)
	var goal := func(node: int, w: int) -> float:
		var cost: float = close.call(node, w)
		return cost if cost < 0.0 or lost else cost + (1.1 if node in _seen else 0.0) + 1.2 * fposmod(luck * 7.13 + float(node) * 0.618, 1.0)
	var path := Clips.route(_node, _node_w, goal, 0.3, 4.2 if lost else 2.4)
	if not path.is_empty():
		_play(Clips.walk(path, _node_m, _node_w))
	elif not lost or not _hop(Clips.nodes_of(_g, _hold_name), _top):
		return
	_rate = (1.15 if lost else STROLL) * (1.0 - 0.25 * _tired(brain, _top))
	_tail = _rate


## Começa um caminho a partir de onde a dupla está, ou emenda no que ainda está tocando.
func _play(next: Clips.Take) -> void:
	if _take != null:
		Clips.join(_take, next)
		return
	Clips.onto(next, _still)
	_take = next
	_take_t = 0.0
	_take_from = 0.0


## Das fichas para a gravação: a posição mais parecida com a pose de agora, no lugar em que os dois estão.
func _enter() -> bool:
	if _now[0] == null or (shown[0] as PackedVector3Array).is_empty():
		return false
	var k := _scale()
	var list := Clips.nodes_of(_g, _hold_name)
	if list.is_empty():
		return false
	var goal := PackedVector3Array()
	for who in 2:
		var p: PackedVector3Array = shown[_top if who == 0 else 1 - _top]
		for a in PAIRS:
			goal.append(p[a.y])
	var best := INF
	for node in list:
		for mirror in 2:
			var pose := Clips.rest(node, mirror)
			var have := PackedVector3Array()
			for who in 2:
				for a in PAIRS:
					have.append(pose[who * J + a.x] * k)
			var place := Clips.fit(have, goal)
			var off := 0.0
			for n in have.size():
				off += (place * have[n]).distance_to(goal[n])
			if off < best:
				best = off
				_node = node
				_node_m = mirror
				_still = pose
				_spot = Transform3D(place.basis.scaled(Vector3.ONE * k), place.origin * Vector3(1, 0, 1))
	_who = _top
	_node_w = 0
	_pick = 0
	_was = [_now[0], _now[1]]
	_was_t = 0.0
	_was_s = clampf(0.3 + 0.5 * best / float(goal.size()) / _build[_top].u, 0.4, 0.95)
	_seen.append(_node)
	return true


## A tela empurra os dois de volta, e a gravação continua dali.
func _fit_panels(apothem: float, segments: int) -> void:
	var was: Vector3 = (shown[0] as PackedVector3Array)[HIP]
	# Um dedo de folga: o freio das juntas, que vem depois, ainda leva o pé um pouco adiante.
	super(apothem - (0.06 if flowing() else 0.0), segments)
	if flowing():
		_spot.origin += ((shown[0] as PackedVector3Array)[HIP] - was) * Vector3(1, 0, 1)
