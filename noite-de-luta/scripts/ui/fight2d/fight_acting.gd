extends RefCounted
## O que o atleta sente e mostra. O choque do golpe acaba em meio segundo; daqui em diante é gente: sacudir a cabeça,
## fechar a guarda, colar o cotovelo na costela, soltar a perna que doeu, dizer que não foi nada, chamar para a briga,
## recuar com medo ou avançar com raiva. Vale na luta 2D e na 3D, que leem o mesmo gesto pela `motion_cue`, e a reprise
## repete o que a fita guardou.
##
## Nada aqui decide a luta nem gasta sorteio dela: a escolha sai da personalidade, do que aconteceu e do número do lance.

## Duração de cada gesto, em segundos.
const LASTS := {
	"cobre": 1.15, "sacode": 0.95, "limpa": 1.25, "costela": 1.55, "perna": 1.15, "acena": 0.95, "nega": 1.20,
	"chama": 1.45, "abre": 1.30, "luvas": 0.90, "aponta": 1.70, "raiva": 1.10, "recua": 1.25, "respira": 1.90,
	"ajeita": 1.00, "pescoco": 1.20, "peito": 1.05, "postura": 1.10,
}
## Os que abrem a guarda: só com o outro longe, e nunca em quem o jogador controla.
const OPEN := ["chama", "abre", "aponta", "peito", "respira", "ajeita", "postura"]
## Os que contam dor ou susto e não esperam a distância.
const PAIN := ["cobre", "sacode", "costela", "perna", "recua"]
const COOLDOWN := 1.9

## Medo, raiva, dor e confiança de cada um, de 0 a 1.
var mood: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var _nerve: Array[Vector3] = [Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.5, 0.5)]
var _ways := [{}, {}]
## O gesto que está no corpo: [nome, segundos passados, força], e os que esperam a vez: [nome, atraso].
var _now := [[], []]
var _wait := [[], []]
var _amp := Vector2.ZERO
var _rest := Vector2.ZERO
var _idle := Vector2.ZERO
var _count := 0


## `nerve` é (frieza, ousadia, disciplina), a mesma leitura do resto do palco.
func setup(i: int, nerve: Vector3, manner: Dictionary) -> void:
	_nerve[i] = nerve
	_ways[i] = manner
	mood[i] = Vector4(0.0, 0.0, 0.0, 0.25 + 0.35 * nerve.y)
	reset()


func reset() -> void:
	_now = [[], []]
	_wait = [[], []]
	_amp = Vector2.ZERO
	_rest = Vector2(1.2, 1.7)
	_idle = Vector2.ZERO


static func _roll(n: int, salt: int) -> float:
	return fposmod(sin(float(n) * 12.9898 + float(salt) * 78.233) * 43758.5453, 1.0)


func playing(i: int) -> String:
	return String(_now[i][0]) if not (_now[i] as Array).is_empty() else ""


func _ask(i: int, name: String, delay := 0.0) -> void:
	(_wait[i] as Array).append([name, delay])


## Golpe que chegou. `load` é quanto o corpo sentiu, na mesma conta da reação física (0 a 1,8).
func hit(d: int, zone: String, load: float, rock: float, open_wound: bool, controlled: bool, salt: int) -> void:
	_count += 1
	var a := 1 - d
	var cold := _nerve[d].x
	var bold := _nerve[d].y
	var m := mood[d]
	m.z = minf(1.0, m.z + 0.42 * load)
	m.x = minf(1.0, m.x + 0.24 * load * (1.35 - cold) * (1.25 - 0.8 * bold))
	m.y = minf(1.0, m.y + 0.22 * load * (0.35 + bold))
	m.w = maxf(0.0, m.w - 0.20 * load)
	mood[d] = m
	var other := mood[a]
	other.w = minf(1.0, other.w + 0.16 * load)
	other.x = maxf(0.0, other.x - 0.12 * load)
	mood[a] = other
	_idle[d] = 0.0
	_wait[d] = []
	if load < 0.30:
		return
	var show := float(_ways[d].get("show", 0.0))
	var press := float(_ways[d].get("press", 0.0))
	if rock > 0.34 or load > 1.12:
		# Sentiu mesmo: ninguém debocha disto. Fecha tudo, tenta acordar e procura espaço.
		_ask(d, "cobre")
		_ask(d, "sacode", 0.12)
		if m.x > 0.35:
			_ask(d, "recua", 0.2)
	elif zone == "body":
		if load > 0.52:
			_ask(d, "costela")
		elif bold > 0.62:
			_ask(d, "nega", 0.1)
	elif zone in ["leg", "legs"]:
		if load > 0.46:
			_ask(d, "perna")
		elif show > 0.5:
			_ask(d, "nega", 0.1)
	else:
		var odds := {"sacode": 0.75 + 0.7 * load, "limpa": 1.1 if open_wound else 0.28, "acena": 0.15 + 0.75 * cold * (1.0 - show),
			"nega": 0.10 + 0.95 * maxf(0.0, bold - 0.35) + 0.5 * show, "chama": 1.15 * show + 0.75 * press * bold,
			"raiva": 0.15 + 1.1 * m.y + 0.35 * press, "recua": 0.10 + 1.6 * m.x * (1.0 - bold), "": 0.65 - 0.4 * load}
		if bool(_ways[d].get("smile_hit", false)):
			odds.nega += 1.4
		if controlled:
			for name: String in ["nega", "chama", "acena"]:
				odds[name] = 0.0
		var name := _choose(odds, _count * 7 + salt)
		if name != "":
			_ask(d, name)
	if load > 0.82 and not controlled:
		# Quem acertou também vive o golpe: vai para cima, posa ou bate no peito.
		var cocky := float(_ways[a].get("show", 0.0))
		var after := _choose({"raiva": 0.5 + 0.8 * float(_ways[a].get("press", 0.0)), "postura": 0.15 + 1.1 * cocky, "chama": 0.9 * cocky, "": 1.0}, _count * 13 + salt)
		if after != "":
			_ask(a, after, 0.35)


## Golpe grande que passou no vazio, ou que parou na guarda: quem se livrou pode tripudiar.
func missed(a: int, big: bool, controlled: bool, salt: int) -> void:
	_count += 1
	var d := 1 - a
	var m := mood[a]
	m.y = minf(1.0, m.y + (0.05 if big else 0.02))
	mood[a] = m
	if not big or controlled:
		return
	var show := float(_ways[d].get("show", 0.0))
	var name := _choose({"nega": 0.35 * show + 0.25 * maxf(0.0, _nerve[d].y - 0.5), "chama": 0.55 * show, "": 1.0}, _count * 11 + salt)
	if name != "":
		_ask(d, name, 0.1)


## Queda, defesa de queda, knockdown e fim de assalto mexem com a cabeça mesmo sem gesto.
func shift(i: int, fear: float, anger: float, sure: float) -> void:
	var m := mood[i]
	mood[i] = Vector4(clampf(m.x + fear, 0.0, 1.0), clampf(m.y + anger, 0.0, 1.0), m.z, clampf(m.w + sure, 0.0, 1.0))


static func _choose(odds: Dictionary, n: int) -> String:
	var total := 0.0
	for name: String in odds:
		total += maxf(0.0, float(odds[name]))
	var left := _roll(n, 5) * total
	for name: String in odds:
		left -= maxf(0.0, float(odds[name]))
		if left <= 0.0:
			return name
	return ""


## `free` diz se cada um está em pé, sem golpe saindo nem chegando; `room` é a folga entre os dois (0 colados, 1 longe);
## `closing` é o que falta do fim da luta, em segundos, ou -1.
func tick(dt: float, free: Array, room: float, tired: Vector2, controlled: int, closing: float) -> void:
	for i in 2:
		var m := mood[i]
		m.x *= exp(-dt / 11.0)
		m.y *= exp(-dt / 16.0)
		m.z *= exp(-dt / 2.6)
		m.w = lerpf(m.w, 0.25 + 0.35 * _nerve[i].y, 1.0 - exp(-dt / 25.0))
		mood[i] = m
		var queue: Array = _wait[i]
		var now: Array = _now[i]
		var able := bool(free[i])
		if not now.is_empty():
			now[1] = float(now[1]) + dt
			var broken: bool = not able or (String(now[0]) in OPEN and room < 0.22)
			_amp[i] = move_toward(_amp[i], 0.0 if broken else 1.0, dt * (9.0 if broken else 7.0))
			if float(now[1]) >= float(LASTS[now[0]]) or (broken and _amp[i] <= 0.0):
				_now[i] = []
				_amp[i] = 0.0
				_rest[i] = 0.0 if not queue.is_empty() else COOLDOWN
			continue
		_rest[i] = maxf(0.0, _rest[i] - dt)
		if not able:
			_idle[i] = 0.0
			for row: Array in queue:
				# O que ficou velho não volta: sacudir a cabeça três segundos depois não quer dizer nada.
				row[1] = float(row[1]) - dt * 0.4
			while not queue.is_empty() and float(queue[0][1]) < -1.1:
				queue.pop_front()
			continue
		_idle[i] += dt
		if not queue.is_empty():
			queue[0][1] = float(queue[0][1]) - dt
			if float(queue[0][1]) <= 0.0 and (room >= 0.30 or String(queue[0][0]) not in OPEN):
				_now[i] = [queue.pop_front()[0], 0.0]
			elif float(queue[0][1]) < -1.4:
				queue.pop_front()
			continue
		if _rest[i] > 0.0 or i == controlled:
			continue
		var name := _alone(i, room, tired[i], closing)
		if name != "":
			_now[i] = [name, 0.0]
		else:
			_rest[i] = 0.8


## Sem nada acontecendo, cada um tem as próprias manias. Cansado respira, o falastrão provoca, o nervoso mexe na luva.
func _alone(i: int, room: float, tired: float, closing: float) -> String:
	_count += 1
	var way: Dictionary = _ways[i]
	var show := float(way.get("show", 0.0))
	var press := float(way.get("press", 0.0))
	var m := mood[i]
	if closing >= 0.0 and closing < 14.0 and room > 0.45 and (show > 0.5 or press > 0.5) and m.x < 0.5 and _roll(_count, i + 31) < 0.5:
		# Últimos segundos da luta: aponta para o meio da lona e pede a troca franca.
		return "aponta"
	var far := smoothstep(0.35, 0.7, room)
	var odds := {"": 2.6, "respira": 2.2 * smoothstep(0.45, 0.85, tired) * far, "chama": (0.85 * show + 0.35 * press * m.w) * far,
		"abre": 0.55 * show * m.w * far, "luvas": 0.35 + 0.35 * m.y, "pescoco": 0.35, "ajeita": 0.30 * far, "peito": 0.35 * press * m.y * far,
		"recua": 0.9 * m.x * (1.0 - _nerve[i].y), "raiva": 0.7 * m.y * press}
	match String(way.get("habit", "")):
		"luvas":
			odds.luvas += 0.9
		"pescoco", "ombros":
			odds.pescoco += 0.9
		"mao_baixa":
			odds.postura = 0.9 * far
			odds.chama += 0.35 * far
		"aponta":
			odds.luvas += 0.4
			odds.chama += 0.3 * far
	return _choose(odds, _count * 17 + i * 5)


## O que vai para a fita: [nome, fase de 0 a 1, força] e o humor.
func cue(i: int) -> Array:
	var now: Array = _now[i]
	if now.is_empty():
		return ["", 0.0, 0.0, mood[i]]
	return [now[0], clampf(float(now[1]) / float(LASTS[now[0]]), 0.0, 1.0), _amp[i], mood[i]]


## O gesto num instante, em alturas de cabeça e no eixo do próprio atleta. As mãos são lugares em volta da cabeça:
## x para a frente, y para baixo, z para fora e w quanto valem.
class Pose extends RefCounted:
	var front := Vector4.ZERO
	var rear := Vector4.ZERO
	var shift := Vector2.ZERO
	var tilt := 0.0
	var chin := 0.0
	var nod := 0.0
	var shake := 0.0
	var roll := 0.0
	var shell := 0.0
	var lift := 0.0
	var strain := 0.0
	var ache := 0.0
	var gasp := 0.0
	var smile := 0.0
	var talk := 0.0


static func _in_out(p: float, enter: float, leave: float) -> float:
	return smoothstep(0.0, enter, p) * (1.0 - smoothstep(leave, 1.0, p))


static func pose(act: Array) -> Pose:
	var o := Pose.new()
	if act.size() < 4:
		return o
	var m: Vector4 = act[3]
	# O humor pesa o tempo todo: o medo encolhe e recua, a raiva inclina, a confiança baixa as mãos e ergue o queixo.
	var fear := maxf(0.0, m.x - 0.12)
	var sure := maxf(0.0, m.w - 0.45) * (1.0 - m.x)
	o.shift = Vector2(-0.26 * fear + 0.17 * m.y * (1.0 - m.x) - 0.10 * m.z, 0.15 * fear + 0.11 * m.y + 0.10 * m.z)
	o.tilt = 0.10 * m.y - 0.05 * fear - 0.07 * sure
	o.chin = 0.10 * fear + 0.05 * m.y - 0.10 * sure
	o.shell = clampf(0.55 * fear + 0.30 * m.z - 0.2 * sure, 0.0, 0.7)
	o.strain = 0.55 * m.y
	o.ache = 0.35 * m.z
	var name := String(act[0])
	var amp := float(act[2])
	if name == "" or amp <= 0.001:
		return o
	var p := float(act[1])
	var w := _in_out(p, 0.16, 0.76) * amp
	match name:
		"cobre":
			# As duas luvas na testa, cotovelos juntos, e o corpo encolhe em dois tempos.
			var flinch := maxf(0.0, sin(p * TAU * 1.5)) * w
			o.front = Vector4(0.46, 0.10, 0.30, w)
			o.rear = Vector4(0.36, 0.05, 0.34, w)
			o.shift += Vector2(-0.34 * w - 0.10 * flinch, 0.42 * w + 0.12 * flinch)
			o.tilt += 0.16 * w + 0.05 * flinch
			o.chin += 0.20 * w
			o.strain = maxf(o.strain, 0.9 * w)
			o.ache = maxf(o.ache, 0.55 * w)
		"sacode":
			# Pisca forte e balança a cabeça para acordar, cada vez mais curto.
			var wave := sin(p * TAU * 3.0) * w * (1.0 - 0.55 * p)
			o.shake = 0.62 * wave
			o.nod = 0.16 * wave + 0.12 * w
			o.roll = 0.10 * sin(p * TAU * 3.0 + 0.8) * w
			o.front = Vector4(0.80, 0.34, 0.36, 0.7 * w)
			o.rear = Vector4(0.42, 0.24, 0.40, 0.8 * w)
			o.shift += Vector2(-0.22, 0.10) * w
			o.ache = maxf(o.ache, 0.85 * w * (1.0 - smoothstep(0.35, 0.7, p)))
		"limpa":
			# Passa a luva no rosto e confere se saiu sangue.
			var wipe := smoothstep(0.12, 0.45, p)
			var look := smoothstep(0.50, 0.64, p) * (1.0 - smoothstep(0.80, 1.0, p))
			o.rear = Vector4(lerpf(0.47, 0.72, look), lerpf(0.05, 0.62, look), lerpf(0.30, -0.12, wipe), w)
			o.front = Vector4(0.95, 0.30, 0.34, 0.75 * w)
			o.nod = 0.34 * look * w
			o.shake = -0.18 * sin(PI * wipe) * w
			o.shift.x -= 0.24 * w
		"costela":
			# O ar saiu: cotovelo colado, tronco fechado em cima da dor e passo para trás.
			var gulp := (0.5 + 0.5 * sin(p * TAU * 2.0)) * w
			o.front = Vector4(0.44, 1.22, 0.30, w)
			o.rear = Vector4(0.44, 0.20, 0.36, w)
			o.shift += Vector2(-0.42 * w, 0.34 * w + 0.07 * gulp)
			o.tilt += 0.27 * w + 0.05 * gulp
			o.chin -= 0.10 * w
			o.ache = maxf(o.ache, w * (0.95 - 0.35 * p))
			o.gasp = 0.5 * w + 0.5 * gulp
		"perna":
			# Tira o peso da perna que levou, solta o joelho e pisa de novo com cuidado.
			var kick := maxf(0.0, sin(p * TAU * 2.0)) * w
			o.lift = 0.30 * w * (1.0 - smoothstep(0.55, 0.8, p)) + 0.22 * kick
			o.shift += Vector2(-0.34 * w, 0.07 * w)
			o.tilt -= 0.05 * w
			o.front = Vector4(0.88, 0.42, 0.42, 0.6 * w)
			o.ache = maxf(o.ache, 0.75 * w * (1.0 - 0.6 * p))
		"acena":
			# "Boa." Reconhece o golpe sem tirar o olho.
			o.nod = 0.30 * maxf(0.0, sin(p * TAU * 2.0)) * w
			o.front = Vector4(0.92, 0.52, 0.42, 0.55 * w)
			o.smile = 0.5 * w
		"nega":
			# "Não doeu." Cabeça de um lado para o outro, queixo erguido e meio sorriso.
			o.shake = 0.42 * sin(p * TAU * 2.0) * w
			o.chin -= 0.16 * w
			o.tilt -= 0.09 * w
			o.front = Vector4(0.86, 0.78, 0.56, 0.72 * w)
			o.rear = Vector4(0.52, 0.72, 0.52, 0.6 * w)
			o.smile = w
			o.talk = 0.6 * w * absf(sin(p * 21.0))
		"chama":
			# Mãos abertas na cintura, puxando o outro para a briga.
			var pull := maxf(0.0, sin(p * TAU * 2.5)) * w
			o.front = Vector4(1.42 - 0.62 * pull, 1.62 - 0.78 * pull, 0.72, w)
			o.rear = Vector4(1.18 - 0.52 * pull, 1.72 - 0.78 * pull, 0.80, w)
			o.chin -= 0.20 * w
			o.nod = -0.12 * pull
			o.shift += Vector2(0.10, 0.05) * w
			o.smile = 0.6 * w
			o.talk = 0.8 * w * absf(sin(p * 25.0))
		"abre":
			# Braços abertos: "é só isso?"
			o.front = Vector4(0.66, 1.22, 1.95, w)
			o.rear = Vector4(0.30, 1.26, 1.95, w)
			o.chin -= 0.24 * w
			o.tilt -= 0.13 * w
			o.shake = 0.22 * sin(p * TAU) * w
			o.smile = 0.8 * w
			o.talk = 0.5 * w * absf(sin(p * 19.0))
		"luvas":
			# Bate as luvas uma na outra duas vezes.
			var tap := absf(sin(p * PI * 2.0))
			o.front = Vector4(0.86, 0.72, 0.30 * tap + 0.12, w)
			o.rear = Vector4(0.80, 0.74, 0.30 * tap + 0.12, w)
			o.strain = maxf(o.strain, 0.5 * w)
			o.nod = 0.08 * (1.0 - tap) * w
		"aponta":
			# Aponta para o meio da lona: "vamos trocar aqui".
			var jab := maxf(0.0, sin(p * TAU * 2.0)) * w
			o.front = Vector4(1.05, 1.75 + 0.28 * jab, 0.28, w)
			o.rear = Vector4(0.52, 0.62, 0.50, 0.7 * w)
			o.tilt += 0.17 * w
			o.shift += Vector2(0.12, 0.12) * w
			o.nod = 0.14 * jab
			o.talk = 0.7 * w * absf(sin(p * 23.0))
		"raiva":
			# Morde o protetor, baixa o queixo e vem.
			o.front = Vector4(0.70, 0.30, 0.34, 0.75 * w)
			o.rear = Vector4(0.44, 0.24, 0.38, 0.75 * w)
			o.shift += Vector2(0.32, 0.20) * w
			o.tilt += 0.17 * w
			o.chin += 0.16 * w
			o.nod = 0.10 * maxf(0.0, sin(p * TAU * 2.0)) * w
			o.strain = maxf(o.strain, w)
		"recua":
			# Mão comprida na cara do outro e o corpo indo embora.
			o.front = Vector4(1.72, 0.16, 0.18, 0.9 * w)
			o.rear = Vector4(0.38, 0.12, 0.38, w)
			o.shift += Vector2(-0.42, 0.10) * w
			o.tilt -= 0.13 * w
			o.strain = maxf(o.strain, 0.5 * w)
		"respira":
			# Solta os braços e enche o peito enquanto dá.
			var air := sin(p * TAU * 1.5 - 0.6) * w
			o.front = Vector4(0.78, 2.05 - 0.22 * air, 0.60, w)
			o.rear = Vector4(0.52, 2.10 - 0.22 * air, 0.66, w)
			o.tilt += 0.09 * w - 0.12 * air
			o.shift.y -= 0.07 * air
			o.chin -= 0.10 * air
			o.gasp = w * (0.55 + 0.45 * air)
		"ajeita":
			# Empurra o protetor de boca com o polegar.
			var push := maxf(0.0, sin(p * TAU * 2.0)) * w
			o.rear = Vector4(0.52 - 0.05 * push, 0.24, 0.06, w)
			o.nod = -0.08 * push
		"pescoco":
			o.roll = 0.30 * sin(p * TAU) * w
			o.nod = 0.12 * sin(p * TAU * 2.0) * w
			o.front = Vector4(0.92, 0.55, 0.50, 0.5 * w)
			o.shift.y -= 0.05 * w
		"peito":
			# Bate no peito com a mão de trás.
			var thump := absf(sin(p * PI * 2.5))
			o.rear = Vector4(0.52 + 0.34 * thump, 1.12, 0.06, w)
			o.front = Vector4(0.90, 0.60, 0.46, 0.7 * w)
			o.chin -= 0.14 * w
			o.strain = maxf(o.strain, 0.7 * w)
			o.talk = 0.6 * w * absf(sin(p * 17.0))
		"postura":
			# Mãos embaixo e o rosto oferecido.
			o.front = Vector4(0.62, 2.10, 0.60, w)
			o.rear = Vector4(0.40, 2.14, 0.62, w)
			o.chin -= 0.18 * w
			o.tilt -= 0.10 * w + 0.06 * sin(p * TAU) * w
			o.shift += Vector2(0.10 * sin(p * TAU), 0.03) * w
			o.smile = 0.7 * w
	return o
