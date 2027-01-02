extends RefCounted
## O que toda cena de gente gravada usa (4.63): as tomadas emendadas no tempo, o caminho livre na lona, o contato entre
## dois corpos e a câmera de quem filma com a mão. Cada cena da noite herda daqui; quem escolhe a cena no ar é
## `tv_scenes_3d.gd`. Nada aqui entra na reprise nem gasta sorteio da luta.
const Tape := preload("res://scripts/ui/fight2d/tv_tape.gd")
const Actor := preload("res://scripts/ui/fight2d/tv_actor_3d.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")
const P := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Props := preload("res://scripts/ui/fight2d/ceremony_props_3d.gd")
const FLAT := Vector3(1, 0, 1)
## Rostos: [olho fechado, boca aberta, dente, testa, olho apertado, sorriso].
const FOCUS := [0.06, 0.04, 0.10, 0.42, 0.28, 0.0]
const GLAD := [0.0, 0.10, 0.0, 0.0, 0.30, 1.0]
const URGE := [0.0, 0.30, 0.10, 0.45, 0.10, 0.0]
const WORK := [0.05, 0.05, 0.0, 0.40, 0.30, 0.0]
const ROAR := [0.25, 0.95, 0.15, 0.55, 0.45, 0.25]
const LAUGH := [0.12, 0.24, 0.12, 0.0, 0.45, 1.0]
const MOVED := [0.96, 0.10, 0.0, 0.30, 0.55, 0.45]
const COLD := [0.10, 0.0, 0.30, 0.45, 0.35, 0.0]


## Uma tomada no tempo da cena.
class Take extends RefCounted:
	var clip := ""
	var at := 0.0
	var span := 0.0
	var from := 0.0
	var rate := 1.0
	## Segundos que a tomada leva para pegar o ritmo dela quando o corpo parte parado. 0 já começa no ritmo.
	var warm := 0.0
	var flip := false
	var fade := 0.3
	var where := Transform3D.IDENTITY

	func _init(name := "", start := 0.0, a := 0.0, b := 0.0) -> void:
		clip = name
		at = start
		from = a
		span = b - a

	func frame(t: float) -> PackedVector3Array:
		var f := Tape.read(clip, from + _run(clampf(t - at, 0.0, span)) * rate)
		return Tape.mirror(f) if flip else f

	func _run(t: float) -> float:
		if warm <= 0.0:
			return t
		var on := minf(t, warm)
		return 0.25 * on + 0.375 * on * on / warm + maxf(0.0, t - warm)


## A pose de alguém: os pontos do corpo, para onde olha, o alto da cabeça e quanto cada mão está aberta.
class Look extends RefCounted:
	var p := PackedVector3Array()
	var eyes := Vector3.RIGHT
	var crown := Vector3.UP
	var palms := Vector2(0.3, 0.3)
	## Rosto: olho fechado, boca aberta, dente cerrado, testa franzida, olho apertado, sorriso. Vazio fica o do palco.
	var mood := PackedFloat32Array()
	## Mãos pousadas no corpo de alguém (`rest`), por mão, e para onde sai a pele em cada uma. O passe de contato refaz a
	## conta quando os dois corpos já estão no lugar.
	var rests: Array[Dictionary] = []
	var touch := [Vector3.ZERO, Vector3.ZERO]

	func _init(points := PackedVector3Array(), ahead := Vector3.RIGHT, up := Vector3.UP, hands := Vector2(0.3, 0.3)) -> void:
		p = points
		eyes = ahead
		crown = up
		palms = hands


var v: FightView3D
## O relógio da cena, em segundos.
var clock := 0.0
## Altura do piso da cena. A conta toda é feita com o chão em zero; só a hora de vestir o corpo desce para o piso da arena
## ou para os bastidores.
var floor_y := 0.0
## A câmera desta cena anda fora da jaula e não precisa passar por cima da plateia.
var roams := false
var _yaw := 0.0


func _init(view: FightView3D) -> void:
	v = view


## O plano no ar. Quando o nome muda a câmera cortou, e o contato (`tv_contact_3d.gd`) recomeça a conta.
func cue() -> String:
	return ""


## Este plano continua a câmera que já estava no ar: ninguém mudou de lugar, e a inércia de antes vale.
func joins() -> bool:
	return false


# --- Tomadas --------------------------------------------------------------------------------

## Para onde a tomada anda; parada, para onde o peito olha.
static func way(k: Take) -> Vector3:
	var a := k.frame(k.at)[Capture.HIP]
	var b := k.frame(k.at + k.span)[Capture.HIP]
	var d := (b - a) * FLAT
	return d.normalized() if d.length() > 1.0 else mean_chest(k)


static func mean_chest(k: Take) -> Vector3:
	var sum := Vector3.ZERO
	for i in 7:
		sum += k.frame(k.at + k.span * i / 6.0)[Capture.CHEST_F] * FLAT
	return sum.normalized() if sum.length() > 0.5 else k.frame(k.at)[Capture.CHEST_F]


## Põe a tomada com o quadril do primeiro quadro em `at`, virada para `yaw` (pelo rumo em que anda, ou pelo peito).
static func lay(k: Take, r: Rig2D, at: Vector3, yaw: float, by_chest := false) -> Take:
	var turn := yaw - Actor.yaw_of(mean_chest(k) if by_chest else way(k))
	var basis := Basis(Vector3.UP, -turn)
	k.where = Transform3D(basis, at * FLAT - basis * (k.frame(k.at)[Capture.HIP] * FLAT) * Gait.legs(r, r.height_k))
	return k


## Onde o quadril está no instante `t` da tomada, no chão.
static func foot(k: Take, r: Rig2D, t: float) -> Vector3:
	return k.where * (k.frame(t)[Capture.HIP] * FLAT * Gait.legs(r, r.height_k))


static func index(list: Array[Take], t: float) -> int:
	var n := 0
	for i in list.size():
		if t >= list[i].at:
			n = i
	return n


## Quem veste uma fila de tomadas no instante `t`. A emenda gira o corpo em volta do próprio eixo.
static func pose(r: Rig2D, body: Human3D, list: Array[Take], t: float) -> Look:
	var n := index(list, t)
	var k := list[n]
	var f := k.frame(t)
	var out := Look.new(Actor.points(r, body, f, k.where))
	var see := Actor.gaze(f, k.where)
	out.eyes = see[0]
	out.crown = see[1]
	var w := smoothstep(0.0, k.fade, t - k.at) if n > 0 and k.fade > 0.0 else 1.0
	if w < 1.0:
		var was := list[n - 1]
		var g := was.frame(t)
		var old := Actor.gaze(g, was.where)
		out = mix(Look.new(Actor.points(r, body, g, was.where), old[0], old[1]), out, w)
	return out


static func mix(a: Look, b: Look, w: float) -> Look:
	if w <= 0.0:
		return a
	if w >= 1.0:
		return b
	var out := Look.new(Actor.blend(a.p, b.p, w), turn(a.eyes, b.eyes, w), turn(a.crown, b.crown, w), a.palms.lerp(b.palms, w))
	out.mood = b.mood if w > 0.5 else a.mood
	# A mão pousada entra e sai aos poucos: trocar a lista inteira no meio da mistura fazia a mão dar um salto.
	for e: Dictionary in (b.rests if w > 0.5 else a.rests):
		var soft := e.duplicate()
		soft.w = float(e.w) * absf(2.0 * w - 1.0)
		out.rests.append(soft)
	return out


## Gira um olhar para outro sem passar por cima da cabeça quando os dois são opostos.
static func turn(a: Vector3, b: Vector3, w: float) -> Vector3:
	var x := a.normalized()
	var y := b.normalized()
	if x.dot(y) < -0.96:
		y = (y + Vector3.UP.cross(x) * 0.3).normalized()
	return x.slerp(y, clampf(w, 0.0, 1.0))


func wear(fig: Dictionary, look: Look) -> void:
	var p := look.p
	if floor_y != 0.0:
		p = p.duplicate()
		move(p, Vector3.UP * floor_y)
	Actor.wear(v, fig, p, look.eyes, look.crown, look.palms, look.touch)
	v._tv.contact.take(fig, look, p, floor_y)
	if fig.has("pool"):
		# A sombra desenhada é da lona: fora dela não há onde cair.
		fig.pool.visible = floor_y == 0.0
	if look.mood.size() == 6:
		var m := look.mood
		(fig.body as Human3D).mood(m[0], m[1], m[2], m[3], m[4], m[5])


## Olha para um ponto sem quebrar o pescoço: o olhar não passa de uns 65 graus do peito. O que está atrás ninguém acompanha
## com a cabeça: virar para lá pelo caminho mais curto jogava o queixo para o teto.
static func watch(look: Look, target: Vector3, w := 1.0) -> void:
	var chest := P.chest_of(look.p)
	var to := chest.inverse() * (target - look.p[P.HEAD]).normalized()
	var aside := atan2(to.z, to.x)
	w *= 1.0 - smoothstep(1.95, 2.55, absf(aside))
	if w <= 0.0:
		return
	aside = clampf(aside, -1.15, 1.15)
	var high := clampf(asin(clampf(to.y, -1.0, 1.0)), -1.05, 1.0)
	var want := chest * Vector3(cos(high) * cos(aside), sin(high), cos(high) * sin(aside))
	var front := (chest.x + chest.y * 0.1).normalized()
	var off := front.angle_to(want)
	if off > 1.15:
		want = front.slerp(want, 1.15 / off)
	look.eyes = turn(look.eyes, want, w)
	look.crown = turn(look.crown, (chest.y + Vector3.UP * 0.6).slide(want).normalized(), w)


## Os dois braços de quem mostra o muque, cotovelos na altura do ombro e punhos perto da cabeça.
static func flex(look: Look, r: Rig2D, w: float, t: float) -> void:
	if w <= 0.0:
		return
	var c := P.chest_of(look.p)
	var u := r.height_k
	var squeeze := 0.06 * sin(t * 5.2)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var el := look.p[P.SH + s] + (c.z * z * 0.92 + c.y * (0.30 + squeeze) + c.x * 0.16).normalized() * r.upper_arm * u
		var wr := el + (c.y * 0.84 - c.z * z * (0.52 + squeeze) + c.x * 0.14).normalized() * r.forearm * u
		var fore := look.p[P.WR + s] - look.p[P.EL + s]
		look.p[P.EL + s] = look.p[P.SH + s] + (look.p[P.EL + s] - look.p[P.SH + s]).slerp(el - look.p[P.SH + s], w)
		look.p[P.WR + s] = look.p[P.EL + s] + fore.slerp(wr - el, w)


# --- Lugar na lona --------------------------------------------------------------------------

## Quanto um caminho atrapalha: pisar em alguém (`bodies`: x, z e raio em w) ou sair do octógono.
func trouble(path: PackedVector3Array, rot: Basis, at: Vector3, bodies: PackedVector4Array) -> float:
	var cost := 0.0
	var wall := v._bowl.apothem - 1.25
	for i in path.size():
		var q := at + rot * path[i]
		var late := 1.0 if i > 2 else 0.25
		cost += maxf(0.0, Vector2(q.x, q.z).length() - wall) * 6.0
		for b in bodies:
			cost += maxf(0.0, b.w - Vector2(q.x - b.x, q.z - b.z).length()) * 9.0 * late
	return cost


## O caminho do quadril numa tomada, a partir da origem e andando para +X.
static func steps(r: Rig2D, k: Take) -> PackedVector3Array:
	var out := PackedVector3Array()
	var leg := Gait.legs(r, r.height_k)
	var base := Basis(Vector3.UP, Actor.yaw_of(way(k)))
	var first := k.frame(k.at)[Capture.HIP] * FLAT
	for i in 15:
		out.append(base * ((k.frame(k.at + k.span * i / 14.0)[Capture.HIP] * FLAT - first) * leg))
	return out


## Lugares em que não se pisa: o corpo de quem caiu e o árbitro.
func bodies(hero: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	var down := Steady.points(v._figs[1 - hero])
	if down.size() == P.COUNT:
		for n: int in [P.HEAD, P.HIP, P.KN, P.KN + 1, P.AN, P.AN + 1]:
			out.append(Vector4(down[n].x, 0, down[n].z, 2.1))
	out.append(Vector4(v.brain.ref.px, 0, -v._ref_back, 1.9))
	return out


## Quanta gente fica entre a lente e quem está sendo filmado.
static func hidden(spot: Vector3, yaw: float, far: float, around: PackedVector4Array) -> float:
	var out := 0.0
	var ahead := eye(yaw, 0.0)
	for b in around:
		var at := Vector3(b.x, 0, b.z)
		out += maxf(0.0, b.w - Geometry3D.get_closest_point_to_segment(at, spot + ahead * 1.5, spot + ahead * far).distance_to(at))
	return out


## Num corte a câmera pode reencontrar a pessoa noutro ponto: o mais perto de `at` que tem lona livre em volta e
## ninguém na frente da lente, que fica no meio do octógono.
func clearing(at: Vector3, around: PackedVector4Array, room := 5.4, rim := 8.4) -> Vector3:
	var best := INF
	var out := at
	for i in 24:
		for far: float in [rim - 2.6, rim - 1.2, rim]:
			var q := eye(TAU * i / 24.0, 0.0) * far
			var cost := q.distance_to(at) * 0.16 + absf(far - rim) * 0.2 + hidden(q, Actor.yaw_of(-q), 16.0, around) * 1.5
			for b in around:
				cost += maxf(0.0, room - Vector2(q.x - b.x, q.z - b.z).length()) * 1.2
			if cost < best:
				best = cost
				out = q
	return out


# --- Corpo ----------------------------------------------------------------------------------

static func move(p: PackedVector3Array, by: Vector3) -> void:
	for i in p.size():
		p[i] += by


## Corpo de pé, pés plantados na largura do quadril. `chest` diz para onde o tronco vai.
static func upright(r: Rig2D, body: Human3D, hip: Vector3, chest: Basis, wide := 0.62) -> PackedVector3Array:
	var u := r.height_k
	var p := PackedVector3Array()
	p.resize(P.COUNT)
	var ahead := chest.x.slide(Vector3.UP).normalized()
	var across := ahead.cross(Vector3.UP)
	p[P.HIP] = hip
	p[P.NECK] = hip + chest.y * r.torso_length * u
	p[P.HEAD] = p[P.NECK] + chest.y * (r.neck_length + Rig2D.R_HEAD) * u
	var off := body.shoulder_offset(0, u)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		p[P.HP + s] = hip + across * body.hw * z
		p[P.SH + s] = p[P.NECK] + chest * Vector3(off.x, off.y, absf(off.z) * z)
		var ground := Vector3(hip.x, 0.12 * u, hip.z) + across * wide * u * z + ahead * (0.34 if s == 0 else -0.30) * u
		Actor.step(p, r, s, ground, ahead + across * 0.22 * z)
		p[P.TO + s] = p[P.AN + s] + (ahead + across * 0.28 * z).normalized() * 0.55 * u
		p[P.TO + s].y = 0.05 * u
		p[P.EL + s] = p[P.SH + s] - chest.y * r.upper_arm * u
		p[P.WR + s] = p[P.EL + s] - chest.y * r.forearm * u
	return p


## O tronco inteiro (da bacia para cima) inclina em volta do quadril; as pernas ficam.
static func lean(p: PackedVector3Array, axis: Vector3, angle: float) -> void:
	var rot := Basis(axis.normalized(), angle)
	for i: int in [P.NECK, P.HEAD, P.SH, P.SH + 1, P.EL, P.EL + 1, P.WR, P.WR + 1]:
		p[i] = p[P.HIP] + rot * (p[i] - p[P.HIP])


## Os dois braços de `p` em volta do tronco de `q`: um passa por cima do ombro, o outro por baixo do braço, com a mão
## espalmada nas costas. `over`: o braço de cima (0 direito, 1 esquerdo). `pat` abre a mão de baixo para o tapinha.
static func embrace(look: Look, r: Rig2D, q: PackedVector3Array, other: Rig2D, w: float, over := 0, pat := 0.0) -> void:
	if w <= 0.0:
		return
	var mine := P.chest_of(look.p)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		if s == over:
			# Por cima do ombro: a mão chega na omoplata, o cotovelo fica alto e para fora.
			rest(look, r, s, q, other, "tronco", 0.74, Vector3(-1.0, 0.0, -0.22 * z), mine.z * z + Vector3.UP * 0.9 - mine.x * 0.2, w)
		else:
			# Por baixo do braço: dá a volta pelo lado e fica desse lado das costas. Cruzando o meio, o antebraço passava por
			# dentro da costela dele.
			rest(look, r, s, q, other, "tronco", 0.50, Vector3(-1.0, 0.0, -0.62 * z), mine.z * z * 1.2 - Vector3.UP * 0.35, w, 0.30 * pat)


## Pousa a mão `s` na pele de alguém: `k` é a altura dentro da parte, `way` a direção no peito dele (frente, cima,
## direita) e `lift` o quanto a palma está acima. Fica anotado para o passe de contato refazer com os corpos no lugar.
static func rest(look: Look, r: Rig2D, s: int, q: PackedVector3Array, other: Rig2D, part: String, k: float, way: Vector3, pole: Vector3, w := 1.0, lift := 0.0) -> void:
	if w <= 0.0:
		return
	var e := {"s": s, "who": other, "part": part, "k": k, "way": way, "pole": pole, "w": w, "lift": lift}
	look.rests.append(e)
	look.touch[s] = Actor.press(look.p, r, e, q)


## Palmas: as mãos se encontram na frente do peito, no ritmo de quem aplaude de verdade.
static func clap(look: Look, r: Rig2D, t: float, w := 1.0) -> void:
	if w <= 0.0:
		return
	var c := P.chest_of(look.p)
	var u := r.height_k
	var gap := 0.11 + 0.46 * (0.5 + 0.5 * cos(TAU * t * 2.5))
	var mid := look.p[P.NECK] + (c.x * 1.22 - c.y * 0.78) * u
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var goal := mid + (c.z * z * gap + c.y * 0.06 * z - c.x * 0.26) * u
		Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(goal, w), c.z * z * 0.8 - Vector3.UP * 0.9 - c.x * 0.2)
		look.touch[s] = c.z * z * w
	look.palms = Vector2(0.9, 0.9)


## Tapinha nas costas sem pressa: três seguidos e uma pausa. De 0 (encostada) a 1 (a mão aberta no alto).
static func pats(t: float) -> float:
	var beat := fposmod(t, 3.3)
	return pow(sin(PI * beat * 2.0), 2.0) if beat < 1.5 else 0.0


## Dois abraçados em volta de `mid`: `ahead` é para onde `a` olha. Os dois são gente gravada, parada: os pés ficam onde
## estão e quem fecha o abraço é o tronco. Peito com peito, as cabeças lado a lado e as mãos nas costas do outro. Com
## `part` em 1 eles se afastaram o bastante para se olhar, e `b` segura o pescoço de `a` com as duas mãos. `grab` de 0 a 1
## fecha os braços, para quem ainda está chegando.
func hug(a: Dictionary, b: Dictionary, mid: Vector3, ahead: Vector3, t: float, part := 0.0, pat_a := 0.0, pat_b := 0.0, grab := 1.0) -> Array[Look]:
	var figs := [a, b]
	var rigs: Array[Rig2D] = [a.rig, b.rig]
	var out: Array[Look] = []
	var broad := clampf(0.5 * (rigs[0].chest_k + rigs[1].chest_k), 0.9, 1.25)
	for i in 2:
		var r := rigs[i]
		var u := r.height_k
		var face := ahead if i == 0 else -ahead
		var right := face.cross(Vector3.UP)
		var at := mid - face * 0.77 * broad * u + right * 0.17 * u
		var look := idle(figs[i], at, rad_to_deg(Actor.yaw_of(face)), "fala_calma" if i == 0 else "fala_outro", t + 2.7 * i, 0.5, 0.0, false)
		lean(look.p, right, -lerpf(0.125, -0.03, part) - 0.014 * sin(t * 1.6 + i))
		# Os dois balançam juntos, devagar.
		lean(look.p, face, 0.028 * sin(t * 1.2) * (1.0 if i == 0 else -1.0) * (1.0 - part))
		var tall := (r.neck_length + Rig2D.R_HEAD) * u
		var close := (Vector3.UP * 0.90 + right * 0.40 + face * 0.30).normalized()
		var open := (Vector3.UP * 0.95 + face * 0.20).normalized()
		look.p[P.HEAD] = look.p[P.NECK] + close.slerp(open, part) * tall
		look.eyes = turn((face - right * 0.10 - Vector3.UP * 0.20).normalized(), face, part)
		look.crown = Vector3.UP
		look.palms = Vector2(0.6, 0.6)
		out.append(look)
	var near := (1.0 - smoothstep(0.0, 0.55, part)) * grab
	embrace(out[0], rigs[0], out[1].p, rigs[1], near, 0, pat_a)
	embrace(out[1], rigs[1], out[0].p, rigs[0], near, 0, pat_b)
	if part > 0.0:
		var c := P.chest_of(out[0].p)
		var hold := smoothstep(0.45, 1.0, part)
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			# A mão direita de quem fala cai no lado esquerdo do pescoço do outro.
			rest(out[1], rigs[1], s, out[0].p, rigs[0], "nuca", 0.15, Vector3(-0.15, 0.0, -z), -c.z * z - Vector3.UP * 0.9, hold)
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			rest(out[0], rigs[0], s, out[1].p, rigs[1], "tronco", 0.34, Vector3(0.25, 0.0, -z), c.z * z * 0.8 - Vector3.UP * 0.4, hold)
		watch(out[0], out[1].p[P.HEAD], part)
		watch(out[1], out[0].p[P.HEAD], part)
	return out


# --- No chão --------------------------------------------------------------------------------

## De costas na lona, largado: os braços no chão ao lado do corpo e um joelho meio dobrado. `axis` vai da cabeça para os
## pés. `near` é o lado dele que está para a câmera (0 direito, 1 esquerdo). `stir` de 0 a 1: volta a si, puxa o joelho e
## leva a mão desse lado à barriga. Com `sore` as duas mãos apertam a costela e os joelhos sobem.
static func supine(r: Rig2D, body: Human3D, chest_at: Vector3, axis: Vector3, t: float, stir := 0.0, near := 0, sore := 0.0) -> Look:
	var u := r.height_k
	var p := PackedVector3Array()
	p.resize(P.COUNT)
	var down := (axis * FLAT).normalized()
	var side := Vector3.UP.cross(-down)
	var air := 0.035 * sin(t * 2.1) * u
	var chest := Basis(Vector3.UP, -down, side)
	p[P.HIP] = chest_at * FLAT + down * r.torso_length * 0.55 * u + Vector3.UP * 0.50 * u
	p[P.NECK] = p[P.HIP] - down * r.torso_length * u + Vector3.UP * (0.04 * u + air)
	p[P.HEAD] = p[P.NECK] - down * (r.neck_length + Rig2D.R_HEAD) * u - Vector3.UP * 0.08 * u
	var off := body.shoulder_offset(0, u)
	var belly := p[P.HIP].lerp(p[P.NECK], 0.42) + Vector3.UP * (0.66 * u + air)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		p[P.SH + s] = p[P.NECK] + chest * Vector3(off.x * 0.5, off.y, absf(off.z) * z)
		var loose := p[P.SH + s] + (side * z * (0.92 if s == 0 else 0.66) + down * 2.05) * u
		loose.y = 0.17 * u
		var hold := (stir if s == near else 0.0) if sore <= 0.0 else 1.0
		var goal := belly + side * (z * 0.14 if sore <= 0.0 else 0.42 + 0.10 * z) * u - down * (0.0 if sore <= 0.0 else 0.20 * z) * u
		Actor.reach(p, r, s, loose.lerp(goal, smoothstep(0.0, 1.0, hold)) + Vector3.UP * 0.30 * sin(PI * hold) * u, side * z + Vector3.UP * (0.05 + 0.30 * hold))
		p[P.HP + s] = p[P.HIP] + side * body.hw * z
		# A perna do outro lado fica dobrada; a de cá, esticada, para o rosto não sumir atrás do joelho.
		var bend := 0.0 if s == near and sore <= 0.0 else 0.45 + 0.75 * maxf(stir, sore) * (0.72 if s == near else 1.0)
		var foot := p[P.HP + s] + (down * ((r.thigh_length + r.shin_length) * 0.985 - bend * 1.25) + side * z * 0.34) * u
		foot.y = lerpf(0.30, 0.20, minf(1.0, bend)) * u
		Actor.step(p, r, s, foot, Vector3.UP + side * z * 0.30)
		p[P.TO + s] = p[P.AN + s] + (Vector3.UP * lerpf(0.80, 0.25, minf(1.0, bend)) + down * lerpf(0.30, 0.95, minf(1.0, bend)) + side * z * 0.42).normalized() * 0.55 * u
		p[P.TO + s].y = maxf(p[P.TO + s].y, 0.05 * u)
	return Look.new(p, (Vector3.UP + down * 0.10).normalized(), -down, Vector2(0.6, 0.6) if sore <= 0.0 else Vector2(0.35, 0.35))


## Os dois joelhos na lona, o quadril perto dos calcanhares e o tronco debruçado: quem socorre alguém deitado.
static func on_knees(r: Rig2D, body: Human3D, at: Vector3, yaw: float, t: float, bow: float, high := 1.30) -> Look:
	var u := r.height_k
	var ahead := Vector3(cos(yaw), 0, sin(yaw))
	var across := ahead.cross(Vector3.UP)
	# Quem trabalha ajoelhado balança, respira e troca o peso de joelho: as mãos ficam, o tronco não.
	var chest := Basis(ahead, 0.045 * sin(t * 0.71 + 0.8)) * Basis(across, -(bow + 0.034 * sin(t * 0.93) + 0.016 * sin(t * 2.1))) * Basis(Vector3.UP, 0.05 * sin(t * 0.57)) * Basis(ahead, Vector3.UP, across)
	var p := PackedVector3Array()
	p.resize(P.COUNT)
	p[P.HIP] = at * FLAT + (Vector3.UP * (high + 0.03 * sin(t * 1.1)) + across * 0.07 * sin(t * 0.8) + ahead * 0.04 * sin(t * 0.63)) * u
	p[P.NECK] = p[P.HIP] + chest.y * r.torso_length * u
	p[P.HEAD] = p[P.NECK] + chest.y * (r.neck_length + Rig2D.R_HEAD) * u
	var off := body.shoulder_offset(0, u)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		p[P.SH + s] = p[P.NECK] + chest * Vector3(off.x, off.y, absf(off.z) * z)
		p[P.HP + s] = p[P.HIP] + across * body.hw * z
		var thigh := r.thigh_length * u
		var drop := p[P.HP + s].y - 0.25 * u
		var out := (ahead + across * z * (0.30 if s == 0 else 0.20)).normalized()
		p[P.KN + s] = p[P.HP + s] * FLAT + out * sqrt(maxf(0.0, thigh * thigh - drop * drop)) + Vector3.UP * 0.25 * u
		p[P.AN + s] = p[P.KN + s] + (-ahead + across * z * -0.06 - Vector3.UP * 0.02).normalized() * r.shin_length * u
		p[P.TO + s] = p[P.AN + s] - (ahead * 0.72 + Vector3.UP * 0.30).normalized() * 0.55 * u
		p[P.TO + s].y = maxf(p[P.TO + s].y, 0.04 * u)
		# Mãos na própria coxa, até alguém pedir outra coisa.
		Actor.reach(p, r, s, p[P.HP + s].lerp(p[P.KN + s], 0.62) + (Vector3.UP * 0.34 + across * z * 0.06) * u, across * z - ahead * 0.5)
	return Look.new(p, (ahead - Vector3.UP * 0.5).normalized(), chest.y, Vector2(0.6, 0.6))


## Ajoelhado e debruçado, o pescoço desce até o que ele olha sem dobrar além do que dobra.
static func bow_head(look: Look, r: Rig2D, target: Vector3, w := 0.45) -> void:
	var tall := (r.neck_length + Rig2D.R_HEAD) * r.height_k
	var back := (look.p[P.NECK] - look.p[P.HIP]).normalized()
	var want := (target - look.p[P.NECK]).normalized()
	look.p[P.HEAD] = look.p[P.NECK] + back.slerp(want, w * clampf(1.0 - 0.3 * back.angle_to(want), 0.3, 1.0)).normalized() * tall


## Braço de quem apagou e está deitado: o que sobrou no ar desaba para a lona no plano em que estava.
static func limp(p: PackedVector3Array, r: Rig2D, w: float) -> void:
	var u := r.height_k
	if w <= 0.0 or p[P.NECK].y > 1.35 * u or p[P.HIP].y > 1.35 * u:
		return
	var c := P.chest_of(p)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var wr := p[P.WR + s]
		var rests := Geometry3D.get_closest_point_to_segment(wr, p[P.HIP], p[P.NECK]).distance_to(wr) < 0.95 * u
		if rests or maxf(wr.y, p[P.EL + s].y - 0.25 * u) < 0.55 * u:
			continue
		var dir := (wr - p[P.SH + s]) * FLAT
		var out := (c.z * z * FLAT).normalized() if (c.z * FLAT).length() > 0.3 else (c.x * FLAT).normalized()
		dir = dir.normalized() if dir.length() > 0.9 * u else (out * 0.8 - c.y * FLAT * 0.6).normalized()
		var full := (r.upper_arm + r.forearm) * 0.96 * u
		var fall := maxf(0.0, p[P.SH + s].y - 0.17 * u)
		var goal := p[P.SH + s] * FLAT + dir * sqrt(maxf(0.1, full * full - fall * fall)) + Vector3.UP * 0.17 * u
		Actor.reach(p, r, s, wr.lerp(goal, w), Vector3.UP * 0.2 + dir.cross(Vector3.UP) * z)


# --- De pé ----------------------------------------------------------------------------------

## Alguém de pé esperando: o corpo é gravado, os braços ficam soltos e `hands` deixa passar o gesto da conversa.
func idle(fig: Dictionary, at: Vector3, yaw: float, clip: String, t: float, rate := 0.8, hands := 0.18, show := true) -> Look:
	var r: Rig2D = fig.rig
	var k := Take.new(clip, 0.0, 0.0, Tape.length(clip))
	lay(k, r, at, deg_to_rad(yaw), true)
	var list: Array[Take] = [k]
	var look := pose(r, fig.body, list, fmod(maxf(0.0, t) * rate, k.span))
	var c := P.chest_of(look.p)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var rest := look.p[P.SH + s] + (c.z * z * 0.26 - Vector3.UP * 1.0 + c.x * 0.10).normalized() * (r.upper_arm + r.forearm) * 0.97 * r.height_k
		Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(rest, 1.0 - hands), c.z * z * 0.6 - c.x * 0.8)
	look.palms = Vector2(0.4, 0.4)
	if show:
		wear(fig, look)
	return look


## Um joelho na lona e o tronco debruçado para a frente: gente gravada consolando quem está sentado.
func knelt(r: Rig2D, body: Human3D, at: Vector3, yaw: float, t: float, bow: float) -> Look:
	var k := Take.new("banco_ajoelhado", 0.0, 2.05, 3.35)
	lay(k, r, at, yaw, true)
	# A ida e a volta do mesmo trecho: ninguém fica parado como estátua.
	var beat := absf(fposmod(t * 0.33, 2.0) - 1.0) * k.span
	var list: Array[Take] = [k]
	var look := pose(r, body, list, beat)
	var ahead := Vector3(cos(yaw), 0, sin(yaw))
	lean(look.p, ahead.cross(Vector3.UP), -bow)
	return look


## Os braços de outra gravação no corpo que já está na pose: quem está ajoelhado ou sentado fala com as mãos.
static func borrow_arms(look: Look, r: Rig2D, clip: String, t: float, w: float, flip := false) -> void:
	if w <= 0.0:
		return
	var f := Tape.read(clip, fmod(maxf(0.0, t), Tape.length(clip)))
	if flip:
		f = Tape.mirror(f)
	if f.size() != Tape.COUNT:
		return
	var to := P.chest_of(look.p) * Capture.frame(f[Capture.CHEST_F], f[Capture.CHEST_U]).transposed()
	var u := r.height_k
	for s in 2:
		var up := (to * f[Capture.R_UP if s == 0 else Capture.L_UP]).normalized()
		var fore := (to * f[Capture.R_FORE if s == 0 else Capture.L_FORE]).normalized()
		var el := look.p[P.SH + s] + (look.p[P.EL + s] - look.p[P.SH + s]).normalized().slerp(up, w) * r.upper_arm * u
		var old := (look.p[P.WR + s] - look.p[P.EL + s]).normalized()
		look.p[P.EL + s] = el
		look.p[P.WR + s] = el + old.slerp(fore, w) * r.forearm * u


## Dobra os joelhos com os pés no lugar: o corpo desce `drop` e recua `back`.
static func squat(look: Look, r: Rig2D, drop: float, back := 0.0) -> void:
	var c := P.chest_of(look.p)
	var ahead := c.x.slide(Vector3.UP).normalized()
	var by := Vector3.DOWN * drop - ahead * back
	for n: int in [P.HIP, P.NECK, P.HEAD, P.SH, P.SH + 1, P.EL, P.EL + 1, P.WR, P.WR + 1, P.HP, P.HP + 1]:
		look.p[n] += by
	for s in 2:
		Actor.step(look.p, r, s, look.p[P.AN + s], ahead + c.z * (0.25 if s == 0 else -0.25))


## Um ponto do rosto: `at.x` de -1 (direita da pessoa) a 1 (esquerda dela), `at.y` de -1 (queixo) a 1 (testa).
static func on_face(look: Look, r: Rig2D, at: Vector2) -> Vector3:
	var u := r.height_k
	var right := look.eyes.cross(look.crown).normalized()
	return look.p[P.HEAD] + (look.eyes * (0.60 - 0.22 * at.x * at.x - 0.05 * absf(at.y)) - right * at.x * 0.34 + look.crown * (0.38 * at.y - 0.04)) * u


# --- Rituais --------------------------------------------------------------------------------

## Um joelho na lona, a testa nas mãos juntas; depois os olhos e o dedo para cima.
func pray(r: Rig2D, body: Human3D, at: Vector3, yaw: float, t: float) -> Look:
	var u := r.height_k
	var look := knelt(r, body, at, yaw, t, 0.26 * (1.0 - smoothstep(1.7, 2.2, t)))
	var c := P.chest_of(look.p)
	var up := smoothstep(1.75, 2.25, t)
	var joined := look.p[P.NECK] + (c.x * 0.92 + c.y * 0.18) * u
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var goal := joined + c.z * z * 0.10 * u
		if s == 0:
			goal = goal.lerp(look.p[P.SH] + (Vector3.UP * 2.6 + c.x * 0.5) * u, up)
		else:
			goal = goal.lerp(look.p[P.NECK] + (c.x * 0.55 - c.y * 0.75) * u, up)
		Actor.reach(look.p, r, s, goal, c.z * z * 0.9 - Vector3.UP * 0.6)
	look.eyes = turn((c.x - Vector3.UP * 0.55).normalized(), (c.x + Vector3.UP * 0.95).normalized(), up)
	look.crown = (Vector3.UP + c.x * lerpf(0.5, -0.8, up)).normalized()
	look.palms = Vector2(0.35, 0.5)
	look.mood = face_of(FOCUS, 0.05, 1.0 - up)
	return look


## Os gestos de pé que o atleta tem na ficha, por cima de um corpo que só respira. `t` conta do começo do gesto.
func rite(look: Look, r: Rig2D, kind: String, t: float) -> void:
	var u := r.height_k
	var c := P.chest_of(look.p)
	var ahead := c.x.slide(Vector3.UP).normalized()
	var across := ahead.cross(Vector3.UP)
	match kind:
		"sinal_da_cruz":
			# Testa, peito, ombro esquerdo, ombro direito, o beijo na luva e a mão para cima.
			var head := look.p[P.HEAD]
			var stops := [[0.0, look.p[P.WR]], [0.40, head + (c.x * 0.95 + c.z * 0.55 + Vector3.UP * 0.12) * u],
				[0.68, look.p[P.NECK] + (c.x * 1.02 - c.y * 0.95 + c.z * 0.38) * u], [0.96, look.p[P.SH + 1] + (c.x * 0.86 + c.z * 0.62 - c.y * 0.02) * u],
				[1.24, look.p[P.SH] + (c.x * 1.00 + c.z * 0.30 - c.y * 0.25) * u], [1.52, head + (c.x * 0.98 + c.z * 0.30 - Vector3.UP * 0.48) * u],
				[1.66, head + (c.x * 0.98 + c.z * 0.30 - Vector3.UP * 0.48) * u], [2.05, look.p[P.SH] + (Vector3.UP * 2.30 + c.x * 0.55) * u]]
			Actor.reach(look.p, r, 0, _along(stops, t), c.z * 0.9 - Vector3.UP * 0.6)
			Actor.reach(look.p, r, 1, look.p[P.NECK] + (c.x * 0.85 - c.y * 1.55 - c.z * 0.55) * u, -c.z * 0.9 - Vector3.UP * 0.5)
			var high := smoothstep(1.66, 2.05, t)
			look.eyes = turn((ahead - Vector3.UP * 0.55).normalized(), (ahead + Vector3.UP * 0.80).normalized(), high)
			look.crown = (Vector3.UP + ahead * lerpf(0.5, -0.7, high)).normalized()
			look.palms = Vector2(lerpf(0.30, 0.05, high), 0.10)
			look.mood = face_of(FOCUS, 0.04, 1.0 - high)
		"aponta_ceu":
			var up := smoothstep(0.05, 0.55, t)
			for s in 2:
				var z := 1.0 if s == 0 else -1.0
				var goal := look.p[P.SH + s] + (Vector3.UP * (2.36 + 0.05 * sin(t * 4.0 + s)) + c.x * 0.42 + c.z * z * 0.30) * u
				Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(goal, up), c.z * z * 0.9 + c.x * 0.2)
			look.eyes = turn(look.eyes, (ahead + Vector3.UP * 0.95).normalized(), up)
			look.crown = turn(look.crown, (Vector3.UP - ahead * 0.85).normalized(), up)
			look.palms = Vector2(0.05, 0.05)
			look.mood = face_of([0.55, 0.12, 0.0, 0.20, 0.35, 0.35], 0.12)
		"reverencia", "wai_kru":
			var bow := smoothstep(0.35, 0.95, t) * (1.0 - smoothstep(1.45, 2.05, t))
			lean(look.p, across, -bow * (0.82 if kind == "reverencia" else 0.52))
			c = P.chest_of(look.p)
			for s in 2:
				var z := 1.0 if s == 0 else -1.0
				if kind == "reverencia":
					# Mãos coladas na coxa, costas retas.
					Actor.reach(look.p, r, s, look.p[P.HP + s].lerp(look.p[P.KN + s], 0.62) + (ahead * 0.52 + across * z * 0.20) * u, across * z * 0.9 - ahead * 0.6)
				else:
					# Palmas juntas na altura da testa.
					Actor.reach(look.p, r, s, look.p[P.HEAD] + (c.x * 0.92 - c.y * (0.72 - 0.25 * bow) + c.z * z * 0.26) * u, c.z * z * 0.9 - Vector3.UP * 0.8)
			look.eyes = turn((ahead - Vector3.UP * 0.15).normalized(), (c.x - Vector3.UP * 0.1).normalized(), bow)
			look.crown = c.y
			look.palms = Vector2(0.85, 0.85)
			look.mood = face_of(FOCUS, 0.03, bow)
		"tapa":
			# Bate no peito com o punho, três vezes, e abre os braços.
			var beat := absf(sin(PI * clampf(t / 0.42, 0.0, 3.0)))
			var opened := smoothstep(1.35, 1.75, t)
			var hit := look.p[P.NECK] + (c.x * (0.78 + 0.85 * beat) - c.y * 0.62 + c.z * (0.55 + 0.35 * beat)) * u
			for s in 2:
				var z := 1.0 if s == 0 else -1.0
				var wide := look.p[P.SH + s] + (c.z * z * 1.45 - Vector3.UP * 0.95 + c.x * 0.70) * u
				var goal := hit if s == 0 else look.p[P.SH + 1] + (-c.z * 0.75 - Vector3.UP * 1.45 + c.x * 0.45) * u
				Actor.reach(look.p, r, s, goal.lerp(wide, opened), c.z * z - Vector3.UP * 0.4)
			look.crown = (Vector3.UP - ahead * 0.30 * opened).normalized()
			look.palms = Vector2(0.0, 0.0)
			look.mood = face_of(ROAR, 0.30 + 0.65 * maxf(opened, beat * 0.4))
		"grito":
			# Os músculos todos de uma vez, o corpo curvado e o grito para a casa.
			var w := smoothstep(0.05, 0.40, t)
			squat(look, r, 0.30 * w * u, 0.05 * u)
			lean(look.p, across, -0.24 * w)
			c = P.chest_of(look.p)
			var shake := 0.035 * sin(t * 31.0) * w
			for s in 2:
				var z := 1.0 if s == 0 else -1.0
				var goal := look.p[P.NECK] + (c.x * (1.05 + shake) - c.y * (1.25 + shake) + c.z * z * 0.52) * u
				Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(goal, w), c.z * z * 1.0 + c.y * 0.35)
			look.eyes = (ahead + Vector3.UP * 0.12).normalized()
			look.crown = (Vector3.UP + ahead * 0.05).normalized()
			look.palms = Vector2(0.0, 0.0)
			look.mood = face_of(ROAR, 0.35 + 0.65 * w)
		"pulos":
			# Dois pulos com o joelho no peito, a dobra antes de cada um.
			var beat := fposmod(t, 0.92)
			var air := clampf((beat - 0.30) / 0.52, 0.0, 1.0) if t < 1.84 else 0.0
			var high := 4.0 * air * (1.0 - air)
			var load := smoothstep(0.0, 0.26, beat) * (1.0 - smoothstep(0.28, 0.36, beat)) if t < 1.84 else 0.0
			squat(look, r, 0.62 * load * u, 0.10 * load * u)
			if high > 0.0:
				move(look.p, Vector3.UP * 1.15 * high * u)
				for s in 2:
					Actor.step(look.p, r, s, look.p[P.AN + s] + (Vector3.UP * 1.25 + ahead * 0.35) * high * u, ahead)
					look.p[P.TO + s] = look.p[P.AN + s] + (ahead - Vector3.UP * 0.7 * high).normalized() * 0.55 * u
			c = P.chest_of(look.p)
			for s in 2:
				var z := 1.0 if s == 0 else -1.0
				Actor.reach(look.p, r, s, look.p[P.NECK] + (c.x * 1.15 - c.y * (0.95 - 0.45 * high) + c.z * z * 0.55) * u, c.z * z * 0.8 - Vector3.UP)
			look.palms = Vector2(0.0, 0.0)
			look.mood = face_of(FOCUS, 0.20 + 0.3 * high)


## Um ponto que passa por uma lista de paradas: [[instante, lugar], ...].
static func _along(stops: Array, t: float) -> Vector3:
	for i in range(1, stops.size()):
		if t < float(stops[i][0]):
			var a := float(stops[i - 1][0])
			return (stops[i - 1][1] as Vector3).lerp(stops[i][1], smoothstep(a, float(stops[i][0]), t))
	return stops[-1][1]


# --- Rosto e gente parada -------------------------------------------------------------------

## Um rosto da lista, com a boca e a piscada deste instante.
func face_of(base: Array, open := -1.0, blink := 0.0) -> PackedFloat32Array:
	var m := PackedFloat32Array(base)
	if open >= 0.0:
		# Sorriso com a boca escancarada vira cara de susto.
		m[1] = open if m[5] < 0.9 else minf(open, 0.26)
	m[0] = maxf(m[0], blink)
	return m


## O riso de quem está feliz com alguém: o sorriso fica, a boca abre em ondas curtas.
func joy(seed_t := 0.0) -> PackedFloat32Array:
	var t := clock + seed_t
	return face_of(GLAD, 0.06 + 0.16 * absf(sin(t * 4.3)) * smoothstep(0.1, 0.8, sin(t * 1.1)), wink(seed_t))


## Como está de pé quem só acompanha: "frente" com uma mão sobre a outra na altura do cinto, "costas" com elas atrás,
## "cintura" com as mãos no quadril. Braço solto ao lado do corpo por dez segundos é boneco de loja.
static func posture(look: Look, r: Rig2D, kind: String, w := 1.0) -> void:
	if w <= 0.0:
		return
	var c := P.pelvis_of(look.p)
	var u := r.height_k
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var goal: Vector3
		var pole: Vector3
		match kind:
			"costas":
				goal = look.p[P.HIP] + (-c.x * (0.66 + 0.10 * s) + c.y * 0.16 + c.z * z * 0.10) * u
				pole = c.z * z + c.x * 0.1
			"cintura":
				goal = look.p[P.HIP] + (c.z * z * (0.72 if not r.fem else 0.78) + c.y * 0.34 + c.x * 0.14) * u
				pole = c.z * z - c.x * 0.45
			_:
				goal = look.p[P.HIP] + (c.x * (0.70 + 0.12 * s) + c.y * (0.18 - 0.06 * s) + c.z * z * 0.10) * u
				pole = c.z * z - c.x * 0.5 - c.y * 0.3
		Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(goal, w), pole)
	look.palms = Vector2(0.45, 0.45)


## Luz de câmera: a lâmpada fraca que as câmeras de mão levam em cima da lente. Tira a sombra dos olhos de quem está de
## frente, sem mexer na lona nem na torcida. Vale só para o quadro em que a cena pede.
func lamp(power := 1.0) -> void:
	v._tv.lamp = power


func wink(seed_t: float) -> float:
	return 1.0 if fmod(clock + seed_t, 3.1) < 0.13 else 0.0


## A boca de quem fala sem gravação.
func chatter(seed_t := 0.0) -> float:
	return 0.10 + 0.50 * absf(sin(clock * 8.1 + seed_t)) * (0.55 + 0.45 * sin(clock * 2.3 + seed_t))


## Alguém de pé em `at`, virado para `to`, com a conversa de `clip` nas mãos.
func stand(fig: Dictionary, at: Vector3, to: Vector3, clip: String, phase: float, hands := 0.2) -> Look:
	var look := idle(fig, at, rad_to_deg(Actor.yaw_of((to - at) * FLAT)), clip, clock + phase * 3.0, 0.7, hands, false)
	look.mood = face_of([0.0, 0.05, 0.0, 0.15, 0.1, 0.0], -1.0, wink(phase))
	return look


## A pose que o corpo acabou de receber, no mundo.
func seen(fig: Dictionary) -> Look:
	var p := Steady.points(fig)
	var c := P.chest_of(p)
	var face: Vector3 = fig.get("frame_face", c.x)
	return Look.new(p, face, c.y, Vector2(0.4, 0.4))


func head_of(fig: Dictionary) -> Vector3:
	var p := Steady.points(fig)
	return p[P.HEAD] if p.size() == P.COUNT else Vector3.ZERO


# --- Objetos --------------------------------------------------------------------------------

var _things := {}


## Uma peça pequena que aparece na mão de alguém. `build` monta uma vez; quem não é pedida no quadro fica escondida.
func thing(name: String, build: Callable) -> Node3D:
	if not _things.has(name):
		var n := Node3D.new()
		v._vp.add_child(n)
		build.call(n)
		_things[name] = n
	_things[name].visible = true
	return _things[name]


func put_away() -> void:
	for n: Node3D in _things.values():
		n.visible = false


## A mão fechada em volta de alguma coisa: centro da palma e eixo do antebraço.
static func grip(look: Look, r: Rig2D, s: int) -> Array[Vector3]:
	var along := (look.p[P.WR + s] - look.p[P.EL + s]).normalized()
	return [look.p[P.WR + s] + along * 0.21 * r.height_k, along]


## A lanterninha de exame: a ponta para +Y.
static func penlight(n: Node3D) -> void:
	Props._tube(n, Props._finish(Color("#22262E")), Vector3.UP * 0.0, 0.52, 0.036, 0.036)
	var glow := Props._finish(Color("#FFF6DC"), true)
	Props._tube(n, glow, Vector3.UP * 0.275, 0.03, 0.040, 0.036)


# --- Microfone ------------------------------------------------------------------------------

## Leva o microfone da mão `s` à boca (`w` 1) ou segura na altura do peito (`w` 0).
static func lift_mic(look: Look, r: Rig2D, s: int, w: float) -> void:
	var u := r.height_k
	var c := P.chest_of(look.p)
	var z := 1.0 if s == 0 else -1.0
	var chin := look.p[P.HEAD] + (look.eyes * 0.46 - look.crown * 0.30) * u
	var high := chin + (look.eyes * 0.30 - Vector3.UP * 0.66 + c.z * z * 0.12) * u
	var low := look.p[P.NECK] + (c.x * 1.02 - c.y * 1.25 + c.z * z * 0.30) * u
	Actor.reach(look.p, r, s, low.lerp(high, w), c.z * z * 0.62 - Vector3.UP + c.x * 0.1)


## O microfone na mão `s`, apontado para a boca de `to` (a própria, ou a de quem responde a uma pergunta).
func put_mic(fig: Dictionary, look: Look, s: int, to := Vector3.INF) -> void:
	if fig.has("mic"):
		v._tv.contact.late(_put_mic.bind(fig, look, s, to))


func _put_mic(fig: Dictionary, look: Look, s: int, to: Vector3) -> void:
	var u: float = fig.rig.height_k
	var hand := look.p[P.WR + s] + (look.p[P.WR + s] - look.p[P.EL + s]).normalized() * 0.20 * u
	var mouth := to if to.is_finite() else look.p[P.HEAD] + (look.eyes * 0.46 - look.crown * 0.26) * u
	var axis := (mouth - hand).normalized()
	var tip := hand + axis * clampf(hand.distance_to(mouth) - 0.16 * u, 0.25 * u, 0.50 * u)
	v._seg(fig.mic, hand - axis * 0.33 * u, tip, 0.133 * u)
	fig.mic_flag.position = tip - axis * 0.16 * u
	fig.mic_flag.scale = Vector3(0.25, 0.18, 0.25) * u
	fig.foam.position = tip
	fig.foam.scale = Vector3.ONE * 0.27 * u
	if fig.has("card"):
		# A papeleta na outra mão, de frente para a câmera.
		var o := 1 - s
		var c := P.chest_of(look.p)
		var note := look.p[P.WR + o] + (look.p[P.WR + o] - look.p[P.EL + o]).normalized() * 0.20 * u
		var up := (Vector3.UP + c.x * 0.45).normalized()
		var away := (c.x - Vector3.UP * 0.45).normalized()
		var edge := up.cross(away).normalized()
		var paper := note + (up * 0.30 + away * 0.06) * u
		v._ell(fig.card, paper, edge, up, away, Vector3(0.69, 0.485, 0.041) * u)
		v._ell(fig.gold, paper + up * 0.17 * u, edge, up, away, Vector3(0.696, 0.03, 0.046) * u)
		v._ell(fig.sheet, paper - away * 0.023 * u, edge, up, away, Vector3(0.636, 0.432, 0.006) * u)
		fig.stamp.transform = Transform3D(Basis(edge, up, away).scaled(Vector3.ONE * u), paper + away * 0.037 * u)


## O locutor em cena: o corpo é o de quem fala em público, uma mão no microfone, a outra com a papeleta. `heat` abre o
## gesto e joga a cabeça para trás na hora do nome. `jaw`: a boca da fala gravada, quando há uma.
func announce(fig: Dictionary, at: Vector3, yaw: float, t: float, clip := "fala_calma", heat := 0.0, jaw := -1.0) -> Look:
	var r: Rig2D = fig.rig
	var u := r.height_k
	var k := Take.new(clip, 0.0, 0.0, Tape.length(clip))
	lay(k, r, at, deg_to_rad(yaw), true)
	var list: Array[Take] = [k]
	var look := pose(r, fig.body, list, fmod(maxf(0.0, t), k.span))
	var c := P.chest_of(look.p)
	var ahead := Vector3(cos(deg_to_rad(yaw)), 0, sin(deg_to_rad(yaw)))
	# O olhar vai da papeleta para a casa.
	var read := smoothstep(0.25, 0.75, sin(t * 1.55 + 0.9)) * (1.0 - heat)
	look.eyes = turn(look.eyes, (ahead * 1.0 - Vector3.UP * lerpf(-0.10 - 0.25 * heat, 0.42, read) + c.z * 0.18 * sin(t * 0.8)).normalized(), 0.85)
	look.crown = turn(look.crown, Vector3.UP, 0.6)
	var mic := 1
	lift_mic(look, r, mic, 1.0)
	var o := 1 - mic
	var z := 1.0 if o == 0 else -1.0
	var note := look.p[P.NECK] + (c.x * 1.15 - c.y * (1.30 + 0.06 * sin(t * 2.2)) + c.z * z * 0.34) * u
	var wide := look.p[P.SH + o] + (c.z * z * 1.25 + Vector3.UP * (0.55 + 0.10 * sin(t * 3.1)) + c.x * 0.95) * u
	Actor.reach(look.p, r, o, note.lerp(wide, heat), c.z * z * 0.7 - Vector3.UP)
	look.palms = Vector2(0.32, 0.10) if mic == 1 else Vector2(0.10, 0.32)
	var open := absf(sin(t * 8.3)) * (0.55 + 0.45 * sin(t * 2.1 + 0.4))
	if jaw >= 0.0:
		open = jaw
		heat *= smoothstep(0.0, 0.25, jaw)
	look.mood = PackedFloat32Array([0.0, clampf(0.10 * float(jaw < 0.0) + 0.62 * open + 0.3 * heat, 0.0, 1.0), 0.0, 0.10 + 0.2 * heat, 0.0, 0.18])
	wear(fig, look)
	put_mic(fig, look, mic)
	return look


# --- Câmera ---------------------------------------------------------------------------------

func aspect() -> float:
	return maxf(0.36, float(v._vp.size.x) / maxf(1.0, float(v._vp.size.y)))


## Distância para tudo caber na lente, com folga.
func fit(list: PackedVector3Array, look: Vector3, eye: Vector3, margin: float) -> float:
	var tv := tan(deg_to_rad(v._cam.fov * 0.5))
	var wide := aspect()
	var right := Vector3.UP.cross(eye).normalized()
	var up := eye.cross(right)
	var far := 4.0
	for q in list:
		var e := q - look
		far = maxf(far, e.dot(eye) + maxf((absf(e.dot(right)) + margin) / (tv * wide), (absf(e.dot(up)) + margin) / tv))
	return far


## Lente `fov`, mas a câmera não passa de `most` de distância: na tela em pé quem abre é a lente, e não o recuo para dentro
## da escada, da grade ou da plateia.
func frame_in(list: PackedVector3Array, look: Vector3, from: Vector3, margin: float, fov: float, most: float) -> void:
	v._cam.fov = fov
	for i in 20:
		if fit(list, look, from, margin) <= most or v._cam.fov > 84.0:
			return
		v._cam.fov *= 1.06


## Traz a cabeça de volta para cima dos pés: o tronco inclina para o lado até ela cair em `to` ao longo de `across`.
## É como uma pessoa se segura parada, e o enquadramento conta com isso.
static func settle_head(p: PackedVector3Array, across: Vector3, to: float, most := 0.16) -> void:
	var tall := maxf(0.5, p[P.HEAD].y - p[P.HIP].y)
	var off := p[P.HEAD].dot(across) - to
	# Em volta do eixo que sai do peito: positivo leva a cabeça para o lado contrário de `across`.
	lean(p, across.cross(Vector3.UP), clampf(off / tall, -most, most))


## De onde se olha: `yaw` na mesma conta dos corpos (0 = a câmera está para o lado +X), `pitch` positivo olha de cima.
static func eye(yaw: float, pitch: float) -> Vector3:
	return Vector3(cos(yaw) * cos(pitch), sin(pitch), sin(yaw) * cos(pitch))


## Quem carrega a câmera respira e anda: dois balanços lentos, menores que um palmo.
static func sway(t: float) -> Vector3:
	return Vector3(sin(t * 1.31) + 0.5 * sin(t * 2.87 + 1.0), 0.7 * sin(t * 1.73 + 2.0) + 0.4 * sin(t * 3.9), sin(t * 1.13 + 4.0)) * 0.055


## Leva a câmera: `list` cabe na lente em volta de `look`, de onde `from` diz. `follow`: o quanto ela acompanha por segundo.
func shoot(list: PackedVector3Array, look: Vector3, from: Vector3, margin: float, follow: float, dt: float, cut: bool, near := 8.0, hand := 1.0) -> void:
	var spot := look + from * maxf(near, fit(list, look, from, margin)) + sway(v._t) * hand
	spot.y = maxf(spot.y, floor_y + 0.7)
	place(spot, look, follow, dt, cut)


func place(spot: Vector3, look: Vector3, follow: float, dt: float, cut: bool) -> void:
	if not roams:
		spot = v._above_crowd(spot)
	var k := 1.0 if cut else 1.0 - exp(-follow * dt)
	v._cam_pos = v._cam_pos.lerp(spot, k)
	v._cam_look = v._cam_look.lerp(look, k)
	v._live_distance = 0.0
	v._shot_age = 0.0 if cut else v._shot_age + dt
	if cut:
		_gone.clear()
	_clear_lens()


## Quem já saiu da frente neste plano. Só um corte traz a pessoa de volta: no limite da distância, o balanço da câmera
## fazia ela sumir e aparecer.
var _gone := {}


## Ninguém fica colado na lente: quem está de passagem bem na frente da câmera some do quadro, como se ela
## tivesse escolhido outro palmo de chão.
func _clear_lens() -> void:
	var at := v._cam_pos
	var ahead := (v._cam_look - at).normalized()
	var room := maxf(4.6, at.distance_to(v._cam_look) * 0.52)
	var people: Array = v._cast.values()
	people.append(v._ref_fig)
	people.append_array(v._figs)
	for fig: Dictionary in people:
		if fig.is_empty() or not (fig.root as Node3D).visible or fig in v._subjects:
			continue
		var hip: Vector3 = (fig.root as Node3D).transform * fig.body._world[Body3D.B_PELVIS].origin
		var way_to := (hip - at) * FLAT
		if _gone.has(fig.root) or way_to.length() < 2.6 or way_to.length() < room and way_to.normalized().dot((ahead * FLAT).normalized()) > 0.1:
			_gone[fig.root] = true
			fig.root.visible = false
