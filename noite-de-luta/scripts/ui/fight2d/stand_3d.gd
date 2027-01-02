extends RefCounted
## O atleta em pé, montado de baixo para cima a cada quadro da luta.
##
## Até a 4.63 o palco empurrava o corpo e os pés corriam atrás dele. Em mais da metade do tempo o peso caía fora dos dois
## apoios, o pé de trás vinha arrastado na ponta e cada camada consertava um defeito da anterior. Aqui a ordem é a de uma pessoa:
## o pé pisa, o peso passa para ele e só então a bacia anda.
##
## - A luta diz onde quer o atleta (`Scene.root`) e para onde ele olha. Daqui sai como ele chega lá.
## - O peso é um pêndulo em cima dos pés: só acelera para longe do ponto em que a lona o empurra, e esse ponto nunca sai de
##   debaixo das solas. Quem quer andar para a frente tem de tirar o pé da frente do chão e empurrar com o de trás.
## - O pé do lado para onde ele vai sai primeiro e o outro vem depois, sem cruzar. Um empurrão que joga o peso para fora dos
##   apoios pede um passo daquele lado, e quantos forem precisos.
## - O pé pisado não escorrega. Ele gira na bola, levanta o calcanhar e mais nada.
## - Bacia, tronco, cabeça e mãos são molas em cima disso. Tudo continua de onde estava: depois de um golpe, de uma queda ou de
##   uma pegada, `adopt` recebe o corpo como ele está na tela e a base se refaz em passos.
## - Como o passo acontece veio de 360 passos de boxeadores gravados (`passada.bin`, Carnegie Mellon): quanto dura, quanto o pé
##   sobe, o que o calcanhar faz e quanto a bacia afunda antes de sair e sobe no meio (`_vault`). O balanço do tronco também é de
##   gente (`sway_3d.gd`).
##
## A lona gira embaixo da dupla (`follow_mat`): o que está pisado vai com ela.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Flow := preload("res://scripts/ui/fight2d/strike_flow_3d.gd")
const Sway := preload("res://scripts/ui/fight2d/sway_3d.gd")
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

## Gravidade na escala do corpo, em U/s² (9,81 m/s² com 25,974 cm por U).
const GRAVITY := 37.77
## Quanto do deslocamento do pescoço em relação à bacia puxa o peso junto.
const SHARE := 0.30
## Arranque (U/s²) e velocidade (U/s) do lugar que o corpo persegue: 3 m/s² e 2,6 m/s.
const RUSH := 11.5
const TOP := 10.0
## Velocidade que uma base de luta sustenta trocando passos sem cruzar, em U/s (1,35 m/s).
const CRUISE := 5.2
## Quanto da velocidade do lugar ele adivinha: com tudo, passaria do ponto a cada vez que a luta muda de ideia.
const FORESIGHT := 0.55
## Ângulo que o tornozelo dobra antes de o calcanhar subir, em graus.
const DORSI := 27.0
## Até onde a perna de apoio estica, em pernas.
const REACH := 0.982
## Quanto a bacia aceita descer para uma perna alcançar o pé dela, em pernas. Daí em diante quem espera é o peso: ninguém senta
## para não perder um pé de vista.
const SINK := 0.060
## Até onde o calcanhar sobe para a perna que ficou ainda alcançar a lona, em radianos.
const TIPTOE := 0.87
## Quanto do balanço gravado o corpo leva: a parte de todos e a de quem luta na ponta dos pés.
const LIFE := Vector2(0.60, 0.26)

## Base de cada escola, com a esquerda na frente:
## length, width  distância entre as bolas dos pés na linha da luta e para o lado, em pernas
## tall           altura da bacia, em pernas
## blade, chest   quanto a bacia vira de lado e quanto o peito vira a mais, em graus
## lean           tronco à frente, em graus
## heel           calcanhar de trás no alto, em graus
## front, rear    para onde cada pé aponta, em graus a partir da linha da luta
## load           peso na perna da frente (0 a 1)
## hop            balanço na ponta dos pés (0 a 1)
## pace           cadência da passada
const SCHOOLS := {
	"mma": {"length": 0.63, "width": 0.34, "tall": 0.902, "blade": 30.0, "chest": 3.0, "lean": 12.0, "heel": 6.0, "front": 11.0, "rear": 42.0, "load": 0.50, "hop": 0.28, "pace": 1.0},
	"boxe": {"length": 0.65, "width": 0.30, "tall": 0.898, "blade": 37.0, "chest": 4.0, "lean": 12.0, "heel": 9.0, "front": 15.0, "rear": 46.0, "load": 0.48, "hop": 0.45, "pace": 1.08},
	"thai": {"length": 0.50, "width": 0.34, "tall": 0.930, "blade": 20.0, "chest": 1.0, "lean": 6.0, "heel": 8.0, "front": 5.0, "rear": 34.0, "load": 0.41, "hop": 0.16, "pace": 0.92},
	"kick": {"length": 0.59, "width": 0.32, "tall": 0.912, "blade": 31.0, "chest": 3.0, "lean": 8.0, "heel": 10.0, "front": 11.0, "rear": 43.0, "load": 0.48, "hop": 0.45, "pace": 1.05},
	"dutch": {"length": 0.58, "width": 0.33, "tall": 0.904, "blade": 27.0, "chest": 2.0, "lean": 12.0, "heel": 8.0, "front": 11.0, "rear": 40.0, "load": 0.50, "hop": 0.30, "pace": 1.0},
	"kyokushin": {"length": 0.51, "width": 0.36, "tall": 0.920, "blade": 18.0, "chest": 0.0, "lean": 6.0, "heel": 5.0, "front": 6.0, "rear": 33.0, "load": 0.48, "hop": 0.10, "pace": 0.9},
	"karate": {"length": 0.79, "width": 0.24, "tall": 0.880, "blade": 52.0, "chest": 6.0, "lean": 4.0, "heel": 11.0, "front": 9.0, "rear": 64.0, "load": 0.48, "hop": 0.9, "pace": 1.18},
	"tkd": {"length": 0.69, "width": 0.22, "tall": 0.910, "blade": 56.0, "chest": 6.0, "lean": 4.0, "heel": 13.0, "front": 12.0, "rear": 66.0, "load": 0.46, "hop": 1.0, "pace": 1.22},
	"capoeira": {"length": 0.69, "width": 0.38, "tall": 0.868, "blade": 32.0, "chest": 4.0, "lean": 13.0, "heel": 9.0, "front": 12.0, "rear": 44.0, "load": 0.50, "hop": 0.35, "pace": 1.1},
	"wrestler": {"length": 0.59, "width": 0.42, "tall": 0.862, "blade": 19.0, "chest": 1.0, "lean": 21.0, "heel": 9.0, "front": 6.0, "rear": 30.0, "load": 0.56, "hop": 0.18, "pace": 0.98},
	"greco": {"length": 0.52, "width": 0.43, "tall": 0.882, "blade": 13.0, "chest": 0.0, "lean": 17.0, "heel": 6.0, "front": 5.0, "rear": 26.0, "load": 0.54, "hop": 0.10, "pace": 0.9},
	"judo": {"length": 0.53, "width": 0.39, "tall": 0.906, "blade": 17.0, "chest": 0.0, "lean": 10.0, "heel": 5.0, "front": 6.0, "rear": 30.0, "load": 0.50, "hop": 0.08, "pace": 0.9},
	"sambo": {"length": 0.60, "width": 0.38, "tall": 0.886, "blade": 23.0, "chest": 2.0, "lean": 15.0, "heel": 8.0, "front": 8.0, "rear": 35.0, "load": 0.53, "hop": 0.20, "pace": 0.97},
	"sumo": {"length": 0.48, "width": 0.49, "tall": 0.830, "blade": 8.0, "chest": 0.0, "lean": 21.0, "heel": 3.0, "front": 4.0, "rear": 20.0, "load": 0.54, "hop": 0.0, "pace": 0.8},
	"bjj": {"length": 0.59, "width": 0.35, "tall": 0.900, "blade": 25.0, "chest": 2.0, "lean": 12.0, "heel": 6.0, "front": 9.0, "rear": 37.0, "load": 0.50, "hop": 0.15, "pace": 0.93},
}

## Onde mora cada punho, a partir do centro da cabeça: para a frente, para cima e para o próprio lado, em U.
const LEAD_HAND := Vector3(1.28, -0.66, 0.34)
const REAR_HAND := Vector3(0.60, -0.68, 0.43)


## O jeito deste atleta, já com o que é só dele por cima da escola.
class Manner extends RefCounted:
	var length := 0.63
	var width := 0.34
	var tall := 0.902
	var blade := 30.0
	var chest := 3.0
	var lean := 12.0
	var heel := 6.0
	var front := 11.0
	var rear := 42.0
	var load := 0.5
	var hop := 0.28
	var pace := 1.0
	var lead_hand := LEAD_HAND
	var rear_hand := REAR_HAND


## O que a luta pede neste quadro.
class Scene extends RefCounted:
	var u := 1.0
	## De quem é, para refazer o jeito quando o atleta muda.
	var who: RefCounted
	## Onde a luta quer a bacia, na lona.
	var root := Vector3.ZERO
	## A bacia do outro, na lona, e os olhos dele.
	var foe := Vector3.RIGHT
	var eyes := Vector3.RIGHT
	## O lado da frente: 0 a direita, 1 a esquerda.
	var lead := 1
	var build: Flow.Build
	var manner: Manner
	var tired := 0.0
	var dazed := 0.0
	## Dor em cada perna (direita e esquerda), de 0 a 1.
	var sore := Vector2.ZERO
	## Luvas nas têmporas, braços nas costelas e base baixa de quem espera a entrada nas pernas.
	var cover := 0.0
	var ribs := 0.0
	var brace := 0.0
	## Cabeça fora da linha: para o lado direito dele (x), para trás (y) e joelho dobrado (z).
	var slip := Vector3.ZERO
	## Quanto o braço da frente mede a distância.
	var probe := 0.0
	## 0 no alcance do outro, 1 longe: as mãos descem e o corpo solta.
	var far := 0.0
	var salt := 0.0
	## Pressa: 0 a guarda respira, 1 o corpo se fecha ou sai da linha no tempo de um reflexo.
	var quick := 0.0
	## O que o gesto pede ao tronco: inclinação à frente e giro do peito (radianos, positivo para a esquerda dele), bacia mais baixa
	## e peso à frente (em pernas), queixo guardado.
	var tilt := 0.0
	var twist := 0.0
	var dip := 0.0
	var ahead := 0.0
	var chin := 0.0
	## A cabeça: não (x), ombro a ombro (y) e sim (z), em radianos.
	var crown := Vector3.ZERO
	## A perna da frente no alto, com a canela atravessada na frente do chute.
	var check := 0.0
	## O lugar de cada punho por cima da guarda, a partir da cabeça (frente, cima, para o próprio lado, em U), e quanto vale (w).
	var hold: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]


class Foot extends RefCounted:
	## A bola do pé no mundo e para onde ele aponta.
	var ball := Vector3.ZERO
	var yaw := 0.0
	## Ângulo do calcanhar acima da lona e a velocidade dele.
	var heel := 0.0
	var heel_v := 0.0
	var air := false
	var clock := 0.0
	var span := 0.2
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var from_yaw := 0.0
	var to_yaw := 0.0
	var from_heel := 0.0
	var peak := 0.1
	## Para que lado do próprio pé ele anda: 1 para a frente, -1 para trás.
	var way := 0.0
	var far := 0.0
	## Há quantos segundos pisou, se está girando na bola e se quem o tirou do chão foi um golpe.
	var down := 9.0
	var turning := false
	var swept := false


class Body extends RefCounted:
	var live := false
	var feet: Array[Foot] = [Foot.new(), Foot.new()]
	## O peso: onde está na lona e a velocidade.
	var com := Vector3.ZERO
	var vel := Vector3.ZERO
	## O lugar que o corpo persegue, freado como um corpo.
	var aim := Vector3.ZERO
	var aim_v := Vector3.ZERO
	var aim_a := Vector3.ZERO
	var root := Vector3.ZERO
	var root_v := Vector3.ZERO
	var want := Vector3.ZERO
	var resting := false
	var still := 0.0
	## Para onde a base olha.
	var face := 0.0
	var face_v := 0.0
	var lead := 1
	## Molas: valor e velocidade.
	var high := Vector2.ZERO
	## O que a passada soma à altura da bacia: afunda, sobe, afunda.
	var vault := Vector2.ZERO
	var hips := Vector2.ZERO
	var tilt := Vector2.ZERO
	var ribs := Vector2.ZERO
	var pitch := Vector2.ZERO
	var side := Vector2.ZERO
	## O punho a partir da cabeça, no eixo de quem olha o outro, e a velocidade dele.
	var hand: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var hand_v: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var neck_v := Vector3.ZERO
	var neck := Vector3.ZERO
	var beat := 0.0
	var clock := 0.0
	## O balanço gravado neste quadro (`sway_3d.gd`).
	var breath: Sway.Breath
	## Quanto dele aparece: quem se fecha ou se esquiva segura o corpo.
	var life := 0.0
	var last_step := -1
	var rest := 9.0
	## O pé que vai sair e há quanto tempo o peso está indo para o outro.
	var ready := -1
	var wait := 0.0
	## O meio dos pés, de onde o peso parte, e a velocidade dele.
	var home := Vector3.ZERO
	var home_v := Vector3.ZERO
	## Depois de um tranco o corpo cede e os pés vão buscá-lo: 1 na hora, 0 três décimos depois.
	var loose := 0.0
	## O que sobra da pose de onde ele veio, ponto a ponto, e o tempo que falta para sumir.
	var left := PackedVector3Array()
	var fade := 0.0
	var span := 0.2
	var points := PackedVector3Array()
	var pel := Vector3.UP
	var che := Vector3.UP
	var acc := Vector3.ZERO


## O corpo pronto: os 17 pontos, para onde sobem a bacia e o peito, e o olhar.
class Pose extends RefCounted:
	var at := PackedVector3Array()
	var pel := Vector3.UP
	var che := Vector3.UP
	var gaze := Vector3.RIGHT
	## Giro do crânio em relação ao pescoço, eixo vezes ângulo, e quanto cada mão está aberta (direita, esquerda).
	var turn := Vector3.ZERO
	var palms := Vector2(0.2, 0.2)


var _now: Array[Body] = [Body.new(), Body.new()]
var _sway_tape := Sway.new()
## O relógio da luta: ele freia no impacto e na câmera lenta, e o corpo freia com ele.
var _clock := -1.0
var step := 0.0


func clear() -> void:
	_now = [Body.new(), Body.new()]
	_sway_tape.clear()


## Uma vez por quadro, com o relógio da luta.
func tick(now: float, dt: float) -> void:
	step = clampf(now - _clock, 0.0, dt) if _clock >= 0.0 and now >= _clock else dt
	_clock = now


func drop(i: int) -> void:
	_now[i].live = false


func live(i: int) -> bool:
	return _now[i].live


static func heading(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


static func yaw_of(v: Vector3) -> float:
	return atan2(-v.z, v.x)


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Mola sem passar do ponto: valor e velocidade depois de `dt` segundos, com a rapidez `w`.
static func spring(now: Vector2, goal: float, w: float, dt: float) -> Vector2:
	var y := now.x - goal
	var e := exp(-w * dt)
	var t := (now.y + w * y) * dt
	return Vector2(goal + (y + t) * e, (now.y - w * t) * e)


## O mesmo para um ângulo.
static func spring_angle(now: Vector2, goal: float, w: float, dt: float) -> Vector2:
	var out := spring(Vector2(0.0, now.y), angle_difference(now.x, goal), w, dt)
	return Vector2(now.x + out.x, out.y)


## Uma ondulação lenta que nunca repete, entre -1 e 1.
static func wave(t: float, salt: float) -> float:
	return sin(t + salt * 7.1) * 0.52 + sin(t * 1.713 + salt * 3.7) * 0.31 + sin(t * 2.937 + salt * 11.3) * 0.17


## A linha da luta girou no octógono: o que está pisado continua no mesmo ponto da lona.
func follow_mat(from: Vector2, to: Vector2) -> void:
	var spin := angle_difference(to.x, from.x)
	for b: Body in _now:
		if not b.live:
			continue
		b.com = FightStage2D.on_mat(b.com, from, to)
		if b.home.is_finite():
			b.home = FightStage2D.on_mat(b.home, from, to)
		b.home_v = b.home_v.rotated(Vector3.UP, spin)
		b.aim = FightStage2D.on_mat(b.aim, from, to)
		b.root = FightStage2D.on_mat(b.root, from, to)
		b.want = FightStage2D.on_mat(b.want, from, to)
		b.neck = FightStage2D.on_mat(b.neck, from, to)
		b.vel = b.vel.rotated(Vector3.UP, spin)
		b.aim_v = b.aim_v.rotated(Vector3.UP, spin)
		b.aim_a = b.aim_a.rotated(Vector3.UP, spin)
		b.root_v = b.root_v.rotated(Vector3.UP, spin)
		b.neck_v = b.neck_v.rotated(Vector3.UP, spin)
		b.acc = b.acc.rotated(Vector3.UP, spin)
		b.pel = b.pel.rotated(Vector3.UP, spin)
		b.che = b.che.rotated(Vector3.UP, spin)
		b.face += spin
		b.hips.x += spin
		b.ribs.x += spin
		for foot: Foot in b.feet:
			foot.ball = FightStage2D.on_mat(foot.ball, from, to)
			foot.from = FightStage2D.on_mat(foot.from, from, to)
			foot.to = FightStage2D.on_mat(foot.to, from, to)
			foot.yaw += spin
			foot.from_yaw += spin
			foot.to_yaw += spin
		for n in b.points.size():
			b.points[n] = FightStage2D.on_mat(b.points[n], from, to)
		for n in b.left.size():
			b.left[n] = b.left[n].rotated(Vector3.UP, spin)


## Um tranco no corpo, em U/s: o peso sai andando e os pés vão buscá-lo.
func shove(i: int, by: Vector3) -> void:
	var b := _now[i]
	if not b.live:
		return
	by = flat(by)
	b.vel += by
	b.aim_v += by
	b.loose = maxf(b.loose, clampf(by.length() / 3.0, 0.0, 1.0))
	b.resting = false


## O que a pancada tirou do lugar (`Reel.shed`): a velocidade da base e dos dois pés, e quanto cada um já tinha andado, em U.
func absorb(i: int, got: Array[Vector3], u: float) -> void:
	var b := _now[i]
	if not b.live:
		return
	if got[0] != Vector3.ZERO:
		shove(i, got[0] * u)
	if got[3] != Vector3.ZERO:
		b.com += flat(got[3]) * u
		b.aim += flat(got[3]) * u
	for n in 2:
		if got[1 + n] != Vector3.ZERO:
			sweep(i, n, got[1 + n] * u)
		if got[4 + n] != Vector3.ZERO:
			b.feet[n].ball += flat(got[4 + n]) * u


## A perna `n` foi varrida por um chute: o pé sai do lugar na direção do golpe e pisa onde ele o deixou.
func sweep(i: int, n: int, by: Vector3) -> void:
	var b := _now[i]
	var foot := b.feet[n]
	var go := flat(by) * 0.046
	if not b.live or go.length() < 0.06:
		return
	foot.from = foot.ball
	foot.to = flat(foot.ball) + go
	foot.from_yaw = foot.yaw
	foot.to_yaw = foot.yaw
	foot.from_heel = foot.heel
	foot.far = go.length()
	foot.way = 0.0
	foot.peak = 0.07
	foot.clock = 0.0
	foot.span = 0.15
	foot.air = true
	foot.swept = true
	foot.down = 0.0
	b.ready = -1
	b.wait = 0.0
	b.last_step = n
	b.rest = 0.0


## Onde o peso está, para a luta acertar a conta dela.
func seat(i: int) -> Vector3:
	return _now[i].com


## Os pés que estão no ar: direito e esquerdo.
func lifted(i: int) -> Array[bool]:
	var b := _now[i]
	return [b.live and b.feet[0].air, b.live and b.feet[1].air]


## O corpo passa a ser este, como está na tela: `now` e `was` são as duas últimas poses, `dt` o tempo entre elas.
func adopt(i: int, s: Scene, now: PackedVector3Array, was: PackedVector3Array, pel: Vector3, che: Vector3, dt: float) -> void:
	var b := _now[i]
	var fresh := not b.live
	var per := 1.0 / dt if dt > 0.0001 else 0.0
	if was.size() != now.size():
		was = now
	var m := s.build
	b.live = true
	b.lead = s.lead
	b.com = flat(now[HIP] + (now[NECK] - now[HIP]) * SHARE)
	var before := flat(was[HIP] + (was[NECK] - was[HIP]) * SHARE)
	b.vel = ((b.com - before) * per).limit_length(TOP)
	b.home = Vector3.INF
	b.home_v = Vector3.ZERO
	b.loose = 0.0
	b.acc = Vector3.ZERO
	if fresh:
		b.root = s.root
		b.root_v = Vector3.ZERO
		b.clock = s.salt * 13.0
		b.beat = s.salt * 5.0
	b.vault = Vector2.ZERO
	b.breath = null
	b.life = 0.0
	_sway_tape.calm(i)
	b.aim = b.com
	b.aim_v = b.vel
	b.aim_a = Vector3.ZERO
	b.want = s.root
	b.resting = false
	b.still = 0.0
	b.rest = 9.0
	b.last_step = -1
	b.ready = -1
	var line := s.foe - b.com
	b.face = yaw_of(line) if line.length() > 0.2 * s.u else b.face
	b.face_v = 0.0
	var pelvis := LooseBody._basis(pel, now[HP] - now[HP + 1])
	var chest := LooseBody._basis(che, now[SH] - now[SH + 1])
	b.high = Vector2(now[HIP].y, clampf((now[HIP].y - was[HIP].y) * per, -12.0, 12.0))
	b.hips = Vector2(yaw_of(pelvis.x), 0.0)
	b.ribs = Vector2(yaw_of(chest.x), 0.0)
	b.tilt = Vector2(asin(clampf(pelvis.z.y, -0.9, 0.9)), 0.0)
	var f := heading(b.face)
	var r := f.cross(Vector3.UP)
	var spine := (now[NECK] - now[HIP]).normalized()
	b.pitch = Vector2(atan2(spine.dot(f), spine.y), 0.0)
	b.side = Vector2(atan2(spine.dot(r), spine.y), 0.0)
	b.neck = now[NECK]
	b.neck_v = (now[NECK] - was[NECK]) * per
	for n in 2:
		var foot := b.feet[n]
		var sole := now[TO + n] - now[AN + n]
		var toe := now[TO + n]
		foot.ball = toe
		if flat(sole).length() > 0.08 * s.u:
			foot.yaw = yaw_of(sole)
		foot.heel = clampf(asin(clampf(-sole.y / maxf(sole.length(), 0.01), -1.0, 1.0)), 0.0, 1.05)
		foot.heel_v = 0.0
		foot.turning = false
		foot.swept = false
		foot.down = 0.3
		foot.air = toe.y > 0.10 * s.u
		if foot.air:
			# O pé que ainda vem no ar pousa: o passo começa de onde ele está.
			foot.clock = 0.0
			foot.span = clampf(0.16 + 0.055 * toe.y / s.u, 0.18, 0.34)
			foot.from = toe
			foot.to = flat(toe)
			foot.from_yaw = foot.yaw
			foot.to_yaw = foot.yaw
			foot.from_heel = foot.heel
			foot.peak = 0.0
			foot.way = 0.0
			foot.far = 0.3 * m.leg
		else:
			foot.ball.y = 0.0
		var rel := now[WR + n] - now[HEAD]
		var out := r * (1.0 if n == 0 else -1.0)
		b.hand[n] = Vector3(rel.dot(f), rel.y, rel.dot(out))
		var old := was[WR + n] - was[HEAD]
		b.hand_v[n] = (b.hand[n] - Vector3(old.dot(f), old.y, old.dot(out))) * per
		b.hand_v[n] = b.hand_v[n].limit_length(24.0)
	b.points = now.duplicate()
	b.left = PackedVector3Array()
	b.fade = 0.0


## O corpo neste quadro. `dt` é o relógio da luta: no impacto e na câmera lenta ele freia, e o corpo freia junto.
func drive(i: int, s: Scene, dt: float) -> Pose:
	var b := _now[i]
	if not b.live:
		_plant(b, s)
	var adopted := b.left.is_empty() and not b.points.is_empty() and b.fade == 0.0
	var seen := b.points
	dt = minf(dt, 0.05)
	if dt > 0.0:
		b.clock += dt
		b.rest += dt
		_follow(b, s, dt)
		_look(b, s, dt)
		if s.lead != b.lead:
			b.lead = s.lead
		_plan(b, s, dt)
		_weigh(b, s, dt)
		_step(b, s, dt)
		_breathe(i, b, s, dt)
		_trunk(b, s, dt)
	var out := _shape(b, s, dt)
	if adopted:
		# O que a pose da tela tinha e esta não tem (cotovelo, joelho, cabeça) some em dois décimos, em vez de num quadro.
		b.left.resize(LooseBody.COUNT)
		b.fade = 0.0001
		for n in LooseBody.COUNT:
			b.left[n] = seen[n] - out.at[n] if seen.size() == LooseBody.COUNT else Vector3.ZERO
	if b.fade > 0.0:
		b.fade += dt
		var w := 1.0 - smoothstep(0.0, 1.0, b.fade / b.span)
		if w <= 0.0:
			b.fade = -1.0
		else:
			_mix_left(b, s, out, w)
	b.points = out.at.duplicate()
	b.pel = out.pel
	b.che = out.che
	return out


## Cotovelos, joelhos, pescoço e cabeça vêm de onde estavam. Os pés e a bacia já continuam sozinhos.
static func _mix_left(b: Body, s: Scene, out: Pose, w: float) -> void:
	var m := s.build
	var at := out.at
	for n: int in [NECK, HEAD, SH, SH + 1]:
		at[n] += b.left[n].limit_length(1.2 * s.u) * w
	at[NECK] = at[HIP] + at[HIP].direction_to(at[NECK]) * m.trunk
	at[HEAD] = at[NECK] + at[NECK].direction_to(at[HEAD]) * m.stalk
	for n in 2:
		var hand := at[WR + n] + b.left[WR + n].limit_length(1.5 * s.u) * w * 0.35
		var bend := at[EL + n] + b.left[EL + n].limit_length(1.5 * s.u) * w - (at[SH + n] + hand) * 0.5
		var arm := limb(at[SH + n], hand, bend, m.upper, m.fore)
		at[EL + n] = arm[0]
		at[WR + n] = arm[1]
		var knee := at[KN + n] + b.left[KN + n].limit_length(1.2 * s.u) * w - (at[HP + n] + at[AN + n]) * 0.5
		at[KN + n] = limb(at[HP + n], at[AN + n], knee, m.thigh, m.shin)[0]


## A base parada e inteira deste atleta em cima de `s.root`: de onde a guarda é medida e para onde ele volta.
func rest(i: int, s: Scene) -> Pose:
	var b := Body.new()
	b.clock = _now[i].clock
	_plant(b, s)
	return _shape(b, s, 0.0)


## Nasce em pé, na própria guarda.
static func _plant(b: Body, s: Scene) -> void:
	b.live = true
	b.lead = s.lead
	b.com = flat(s.root)
	b.vel = Vector3.ZERO
	b.home = b.com
	b.aim = b.com
	b.aim_v = Vector3.ZERO
	b.root = s.root
	b.want = s.root
	b.resting = true
	b.face = yaw_of(s.foe - b.com) if flat(s.foe - b.com).length() > 0.01 else 0.0
	var hand := 1.0 if b.lead == 1 else -1.0
	for n in 2:
		var spot := _spot(b, s, n, b.com)
		b.feet[n].ball = spot[0]
		b.feet[n].yaw = spot[1]
		b.feet[n].heel = deg_to_rad(s.manner.heel) if n != b.lead else 0.0
	b.hips = Vector2(b.face - hand * deg_to_rad(s.manner.blade), 0.0)
	b.ribs = Vector2(b.face - hand * deg_to_rad(s.manner.blade + s.manner.chest), 0.0)
	b.pitch = Vector2(deg_to_rad(s.manner.lean), 0.0)
	b.side = Vector2.ZERO
	b.tilt = Vector2.ZERO
	b.high = Vector2(s.manner.tall * s.build.leg, 0.0)
	for n in 2:
		b.hand[n] = _post(b, s, n)
		b.hand_v[n] = Vector3.ZERO
	b.fade = -1.0


## Onde o pé `n` mora quando o peso está em `center`: a bola do pé e para onde ele aponta.
static func _spot(b: Body, s: Scene, n: int, center: Vector3) -> Array:
	var m := s.build
	var w := s.manner
	var f := heading(b.face)
	var r := f.cross(Vector3.UP)
	var ahead := n == b.lead
	var hand := 1.0 if b.lead == 1 else -1.0
	var out := 1.0 if n == 0 else -1.0
	var tired := s.tired
	var length := w.length * (1.0 + 0.10 * s.brace - 0.05 * tired) * m.leg
	var width := w.width * (1.0 + 0.06 * tired + 0.20 * s.brace + 0.12 * s.dazed) * m.leg
	var yaw := b.face - hand * deg_to_rad(w.front if ahead else w.rear)
	# O peso fica entre os meios dos pés; a bola está um palmo à frente do meio.
	var along := length * ((1.0 - w.load) if ahead else -w.load)
	var mid := center + f * along + r * out * width * 0.5
	return [mid + heading(yaw) * 0.16 * m.u, yaw]


## O lugar pedido pela luta, com o arranque e a freada de um corpo. Parado, ele não corre atrás de cada centímetro: a luta mexe o
## lugar dele o tempo todo e quem luta fica plantado até valer um passo.
func _follow(b: Body, s: Scene, dt: float) -> void:
	var u := s.u
	var jump := s.root - b.root
	if jump.length() > 1.6 * u:
		# Um corte: o lugar mudou, ninguém correu até lá.
		b.root_v = Vector3.ZERO
	else:
		b.root_v = b.root_v.lerp((jump / dt).limit_length(TOP * 1.3), 1.0 - exp(-dt / 0.045))
	b.root = s.root
	var off := s.root - b.want
	var slow := b.root_v.length()
	if b.resting:
		if off.length() > 0.34 * u or slow > 3.2 and off.length() > 0.12 * u:
			b.resting = false
			b.still = 0.0
	else:
		b.want = s.root
		b.still = b.still + dt if slow < 1.0 and (b.aim - s.root).length() < 0.12 * u else 0.0
		if b.still > 0.16:
			b.resting = true
	var v := b.root_v if not b.resting else Vector3.ZERO
	var power := (1.0 - 0.30 * s.tired - 0.25 * s.dazed) * (1.0 - 0.22 * maxf(s.sore.x, s.sore.y))
	var w := 8.2
	var pull := (b.want - b.aim) * w * w + (v * FORESIGHT - b.aim_v) * 2.0 * w
	pull = pull.limit_length(RUSH * power)
	b.aim_a = b.aim_a.lerp(pull, 1.0 - exp(-dt / 0.040))
	b.aim_v = (b.aim_v + b.aim_a * dt).limit_length(TOP * power)
	b.aim += b.aim_v * dt
	# O lugar espera o corpo: nunca foge dele mais do que um passo.
	var gap := b.aim - b.com
	var most := 0.50 * s.build.leg
	if gap.length() > most:
		var way := gap.normalized()
		b.aim = b.com + way * most
		# Atrasado, ele não perde a pressa: só não pede mais velocidade do que as pernas dão.
		var run := b.aim_v.dot(way)
		b.aim_v += way * (minf(run, CRUISE * power) - run)


## Ele olha para o outro. A base acompanha com atraso: primeiro a cabeça, depois o peito, depois os pés.
func _look(b: Body, s: Scene, dt: float) -> void:
	var line := flat(s.foe - b.com)
	if line.length() < 0.25 * s.u:
		return
	var turn := spring_angle(Vector2(b.face, b.face_v), yaw_of(line), 9.0, dt)
	b.face = turn.x
	b.face_v = clampf(turn.y, -7.0, 7.0)


## O balanço de quem está vivo na guarda, como foi gravado. Quem levanta a guarda, se esquiva ou está exausto segura o corpo.
func _breathe(i: int, b: Body, s: Scene, dt: float) -> void:
	var brisk := clampf(b.aim_v.length() / 3.2, 0.0, 1.0)
	var tempo := lerpf(0.84, 1.06, s.manner.hop) * s.manner.pace * (1.0 - 0.22 * s.tired)
	b.breath = _sway_tape.breathe(i, dt, brisk, tempo, s.salt, s.lead == 0)
	var own := (LIFE.x + LIFE.y * s.manner.hop) * (1.0 - 0.70 * clampf(maxf(maxf(s.cover, s.ribs), maxf(s.brace, maxf(s.quick, s.check))), 0.0, 1.0)) * (1.0 - 0.25 * s.tired)
	b.life = lerpf(b.life, own, 1.0 - exp(-dt / 0.11))


## O que o balanço gravado pede agora, já no tamanho deste atleta.
static func _felt(b: Body, n: int) -> float:
	return b.breath.at[n] * b.life if b.breath != null else 0.0


## O peso passeia entre os pés.
static func _sway(b: Body, s: Scene) -> Vector3:
	var calm := 1.0 - smoothstep(0.6, 3.0, b.aim_v.length())
	var f := heading(b.face)
	var r := f.cross(Vector3.UP)
	var t := b.clock * s.manner.pace
	var loose := 0.014 + 0.010 * s.manner.hop + 0.030 * s.dazed
	var out := f * (wave(t * 1.9, s.salt) * loose + _felt(b, Sway.FORE)) + r * (wave(t * 1.3, s.salt + 4.0) * (0.010 + 0.050 * s.dazed) + _felt(b, Sway.ACROSS))
	out += f * sin(b.beat * 0.5) * 0.020 * s.manner.hop
	return out * calm * s.build.leg


## Onde o corpo deve estar, e com que velocidade, daqui a `t` segundos. Quem anda conta que pode ter de parar: depois de três
## décimos a pressa vale metade.
static func _later(b: Body, t: float) -> Array[Vector3]:
	var v := (b.aim_v + b.aim_a * minf(t, 0.12)).limit_length(TOP)
	return [b.aim + v * (minf(t, 0.30) + 0.5 * maxf(0.0, t - 0.30)), v if t < 0.30 else v * 0.5]


## O centro da base de quem pisa daqui a `t`: a passada cai além do lugar, para o corpo passar por cima dela.
static func _center(b: Body, s: Scene, t: float) -> Vector3:
	var next := _later(b, t)
	return next[0] + next[1] * 0.5 * lerpf(0.24, 0.15, _hurry(b, s))


## Onde o peso descansa com os pés em `one` e `two`.
static func _between(b: Body, s: Scene, one: Vector3, two: Vector3) -> Vector3:
	return (flat(one) - (_spot(b, s, 0, Vector3.ZERO)[0] as Vector3) + flat(two) - (_spot(b, s, 1, Vector3.ZERO)[0] as Vector3)) * 0.5


## Com que pressa ele troca de pé: 0 ajeitando a base, 1 correndo atrás do lugar.
static func _hurry(b: Body, s: Scene) -> float:
	return clampf(maxf(smoothstep(0.8, 4.5, b.aim_v.length()), smoothstep(1.2, 4.5, b.vel.length())), 0.0, 1.0) * (1.0 - 0.35 * s.tired)


## Quanto dura um passo. No treino gravado, 0,21 s num passo de um palmo e 0,30 num de meia perna; com pressa, um sexto a menos.
static func _span(b: Body, s: Scene, far: float) -> float:
	var pace := s.manner.pace * (1.0 - 0.20 * s.tired - 0.12 * s.dazed)
	return clampf((0.142 + 0.33 * far / s.build.leg) * lerpf(1.06, 0.83, _hurry(b, s)) / pace, 0.165, 0.42)


## Quanto tempo os dois pés ficam na lona entre um passo e outro.
static func _pause(b: Body, s: Scene) -> float:
	return lerpf(0.13, 0.025, _hurry(b, s)) * (1.0 + 0.5 * s.tired)


## Qual pé sai agora, com os pés em `balls` e o corpo indo para `center`; -1 se a base serve. `last` é o que pisou por último,
## se ele ainda está no embalo.
func _pick(b: Body, s: Scene, balls: Array[Vector3], yaws: Array[float], center: Vector3, last: int) -> int:
	var leg := s.build.leg
	var speed := b.aim_v.length()
	var thr := (0.100 + 0.024 * minf(speed, 5.0) / s.u) * leg
	if last >= 0:
		# No embalo o outro pé completa o passo: a base não fica aberta.
		thr = minf(thr, 0.085 * leg)
	var need: Array[float] = [0.0, 0.0]
	var gap: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for n in 2:
		var spot := _spot(b, s, n, center)
		gap[n] = flat((spot[0] as Vector3) - balls[n])
		need[n] = gap[n].length() / thr
		# Torto demais para girar na bola: só pisando de novo.
		var turn := absf(angle_difference(yaws[n], spot[1]))
		if turn > 0.50:
			need[n] = maxf(need[n], (turn - 0.50) / 0.35 + 1.0)
	if last >= 0:
		var other := 1 - last
		if need[other] >= 1.0:
			return other
		return last if need[last] >= 1.6 else -1
	if maxf(need[0], need[1]) < 1.0:
		return -1
	# O pé do lado para onde ele vai sai primeiro, a não ser que já esteja lá e o outro tenha ficado para trás.
	var common := gap[0] + gap[1]
	var way := common.normalized() if common.length() > 0.04 * leg else Vector3.ZERO
	var first := 0 if flat(balls[0] - balls[1]).dot(way) > 0.0 else 1
	if way == Vector3.ZERO:
		return 0 if need[0] > need[1] else 1
	if gap[1 - first].dot(way) - gap[first].dot(way) > 0.20 * leg or need[first] < 0.45:
		return 1 - first
	return first


## O peso anda com os pés: o lugar dele é o meio da base, e a base só muda quando um pé pisa em outro lugar. Enquanto um pé está no ar
## o meio anda com ele, e o corpo pende um pouco para a perna que ficou.
func _weigh(b: Body, s: Scene, dt: float) -> void:
	var leg := s.build.leg
	var f := heading(b.face)
	var r := f.cross(Vector3.UP)
	var spots: Array[Vector3] = [flat(b.feet[0].ball), flat(b.feet[1].ball)]
	var hang := Vector3.ZERO
	for n in 2:
		var foot := b.feet[n]
		if foot.air:
			# O corpo sai junto com o pé e não espera ele chegar.
			var k := clampf(foot.clock / foot.span, 0.0, 1.0)
			spots[n] = flat(foot.from).lerp(flat(foot.to), lerpf(k, smoothstep(0.0, 1.0, k), 0.35))
			hang = flat(b.feet[1 - n].ball - foot.ball) * sin(PI * k) * lerpf(0.09, 0.03, _hurry(b, s))
	var mid := _between(b, s, spots[0], spots[1])
	if b.ready >= 0:
		# Antes de um pé sair, o peso começa a passar para o outro. Quem luta mal se desloca para isso: o passo é curto e o corpo segue.
		hang = flat(b.feet[1 - b.ready].ball - b.feet[b.ready].ball) * lerpf(0.07, 0.03, _hurry(b, s))
	# Com os dois pés no lugar o peso ainda passeia entre eles: acompanha o outro sem precisar de um passo.
	var lean := flat(b.aim - mid)
	mid += f * clampf(lean.dot(f) * 0.6, -0.13 * leg, 0.13 * leg) + r * clampf(lean.dot(r) * 0.6, -0.05 * leg, 0.05 * leg)
	mid += hang + _sway(b, s) + f * clampf(s.ahead, -0.20, 0.20) * leg
	if s.check > 0.0:
		# Uma perna no alto: o peso inteiro em cima da outra.
		mid = mid.lerp(flat(b.feet[1 - b.lead].ball) - heading(b.feet[1 - b.lead].yaw) * 0.14 * s.u, 0.88 * s.check)
	# Perna machucada descarrega: o peso mora na outra.
	mid += flat(b.feet[0].ball - b.feet[1].ball) * clampf(s.sore.y - s.sore.x, -1.0, 1.0) * 0.16
	if b.home.is_finite():
		b.home_v = b.home_v.lerp(((mid - b.home) / dt).limit_length(TOP), 1.0 - exp(-dt / 0.050))
	b.home = mid
	b.loose = maxf(0.0, b.loose - dt / 0.34)
	var w := lerpf(lerpf(12.0, 19.0, maxf(s.check, 0.5 * s.quick)), 4.5, b.loose) * (1.0 - 0.15 * s.tired)
	var was := b.vel
	var left := dt
	while left > 0.00001:
		var h := minf(left, 1.0 / 120.0)
		left -= h
		var pull := (mid - b.com) * w * w + (b.home_v * 0.72 - b.vel) * 2.0 * w
		b.vel += pull.limit_length(RUSH * 1.9) * h
		b.com += b.vel * h
	_hold(b, s, dt)
	b.acc = b.acc.lerp((b.vel - was) / dt, 1.0 - exp(-dt / 0.055))


## O peso não foge do pé que está na lona: com a bacia na altura mais baixa que ela aceita e o calcanhar no alto, a perna tem um
## alcance. Perto dele o corpo já segura; no fim dele, para.
static func _hold(b: Body, s: Scene, dt: float) -> void:
	var m := s.build
	var low := maxf(0.60, s.manner.tall - SINK - s.dip - 0.055 * s.brace) * m.leg
	var hip := _hip_at(b, s)
	var side := heading(b.hips.x).cross(Vector3.UP)
	for n in 2:
		var foot := b.feet[n]
		if foot.air:
			continue
		var ankle := _ankle(foot, s.u, TIPTOE)
		var away := flat(hip) + side * m.half * (1.0 if n == 0 else -1.0) - flat(ankle)
		var most := sqrt(maxf(0.04, pow(REACH * m.leg, 2.0) - pow(low - ankle.y, 2.0)))
		var far := away.length()
		if far <= 0.80 * most:
			continue
		var out := away / far
		var go := b.vel.dot(out)
		if go > 0.0:
			b.vel -= out * go * (1.0 - exp(-dt * 26.0 * smoothstep(0.80, 1.0, far / most)))
		if far > most:
			b.com -= out * (far - most)


## Quem pisa agora, e onde.
func _plan(b: Body, s: Scene, dt: float) -> void:
	var leg := s.build.leg
	for foot: Foot in b.feet:
		if foot.air:
			b.ready = -1
			b.wait = 0.0
			_retarget(b, s, foot)
			return
	var balls: Array[Vector3] = [flat(b.feet[0].ball), flat(b.feet[1].ball)]
	var yaws: Array[float] = [b.feet[0].yaw, b.feet[1].yaw]
	var best := _pick(b, s, balls, yaws, _center(b, s, 0.20), b.last_step if b.rest < 0.22 else -1)
	if best < 0 and b.rest > 0.45 + 0.5 * absf(wave(b.clock, s.salt)):
		# Parado, a base torta se ajeita sem pressa.
		var most := 0.075 * leg
		for n in 2:
			var e := flat((_spot(b, s, n, b.aim)[0] as Vector3) - balls[n]).length()
			if e > most:
				most = e
				best = n
	if best < 0:
		b.ready = -1
		b.wait = 0.0
		return
	if best != b.ready:
		b.ready = best
		b.wait = 0.0
	b.wait += dt
	# O pé só sai quando o outro já pisou e o peso começou a ir para ele.
	if b.wait >= _pause(b, s) and b.feet[1 - best].down >= 0.5 * _pause(b, s):
		_lift(b, s, best)
		b.ready = -1
		b.wait = 0.0


## O lugar onde o pé `n` vai pisar daqui a `left` segundos, com o passo que uma perna dá.
func _landing(b: Body, s: Scene, n: int, left: float) -> Array:
	var spot := _spot(b, s, n, _center(b, s, left))
	return [_allowed(b, s, n, spot[0], b.feet[n].from if b.feet[n].air else b.feet[n].ball, b.feet[1 - n].ball), spot[1]]


## Até onde a perna vai sem cruzar nem fechar a base: o pé `n` sai de `from` e o outro está em `stay`.
static func _allowed(b: Body, s: Scene, n: int, to: Vector3, from: Vector3, stay: Vector3) -> Vector3:
	var leg := s.build.leg
	var f := heading(b.face)
	var r := f.cross(Vector3.UP)
	var out := 1.0 if n == 0 else -1.0
	var ahead := 1.0 if n == b.lead else -1.0
	var rel := to - flat(stay)
	var wide := rel.dot(r) * out
	to += r * out * (clampf(wide, 0.17 * leg, lerpf(0.60, 0.80, _hurry(b, s)) * leg) - wide)
	var long := rel.dot(f) * ahead
	to += f * ahead * (clampf(long, 0.24 * leg, 0.98 * leg) - long)
	return flat(from) + flat(to - from).limit_length(0.82 * leg)


func _lift(b: Body, s: Scene, n: int) -> void:
	var m := s.build
	var foot := b.feet[n]
	var spot := _landing(b, s, n, 0.20)
	var go := flat((spot[0] as Vector3) - foot.ball).limit_length(0.80 * m.leg)
	foot.span = _span(b, s, go.length())
	foot.air = true
	foot.turning = false
	foot.clock = 0.0
	foot.from = foot.ball
	foot.to = flat(foot.ball) + go
	foot.from_yaw = foot.yaw
	foot.to_yaw = foot.yaw + angle_difference(foot.yaw, spot[1])
	foot.from_heel = foot.heel
	foot.far = go.length()
	# A bola do pé da frente passa a 4 ou 5 cm da lona; a do de trás, um dedo acima.
	foot.peak = clampf((0.031 if n == b.lead else 0.040) + 0.046 * foot.far / m.leg, 0.032, 0.078) * m.leg
	foot.way = clampf(go.dot(heading(foot.yaw)) / maxf(0.12 * m.leg, go.length()), -1.0, 1.0)
	foot.down = 0.0
	b.last_step = n
	b.rest = 0.0


## O pé no ar ainda escolhe onde pisar, até pouco antes de pousar.
func _retarget(b: Body, s: Scene, foot: Foot) -> void:
	var n := b.feet.find(foot)
	var k := foot.clock / foot.span
	if k > 0.78 or foot.swept:
		return
	var spot := _landing(b, s, n, foot.span - foot.clock)
	var go := flat((spot[0] as Vector3) - flat(foot.from)).limit_length(0.86 * s.build.leg)
	var w := 0.34 * (1.0 - smoothstep(0.40, 0.78, k))
	foot.to = foot.to.lerp(flat(foot.from) + go, w)
	foot.to_yaw += angle_difference(foot.to_yaw, spot[1]) * w


## Os pés: no ar eles vão, na lona eles só giram na bola e mexem o calcanhar.
func _step(b: Body, s: Scene, dt: float) -> void:
	var m := s.build
	var hand := 1.0 if b.lead == 1 else -1.0
	for n in 2:
		var foot := b.feet[n]
		var ahead := n == b.lead
		var home := b.face - hand * deg_to_rad(s.manner.front if ahead else s.manner.rear)
		if foot.air:
			foot.clock += dt
			var k := clampf(foot.clock / foot.span, 0.0, 1.0)
			# Sai do repouso, corre e chega freando, um pouco mais depressa na saída.
			var q := pow(k, 0.92)
			var e := q * q * q * (10.0 + q * (6.0 * q - 15.0))
			var at := foot.from.lerp(foot.to, e)
			# O outro pé está no caminho: contorna por fora dele.
			var other := b.feet[1 - n].ball
			var line := flat(foot.to - foot.from)
			if line.length() > 0.25 * m.leg:
				var d := line.normalized()
				var along := flat(other - foot.from).dot(d)
				if along > 0.0 and along < line.length():
					var across := flat(other - foot.from) - d * along
					var room := 0.62 * s.u - across.length()
					if room > 0.0:
						var clear := -across.normalized() if across.length() > 0.02 else heading(b.face).cross(Vector3.UP) * (1.0 if n == 0 else -1.0)
						at += clear * room * sin(PI * k)
			var height := foot.peak * sin(PI * pow(k, 0.85))
			at.y = foot.from.y * (1.0 - smoothstep(0.0, 0.8, k)) + height
			foot.ball = at
			foot.yaw = lerp_angle(foot.from_yaw, foot.to_yaw, smoothstep(0.05, 0.92, k))
			# O calcanhar, como foi gravado: andando para a frente ele sobe na saída e a sola chega inteira; para trás sobe no fim,
			# porque quem pisa primeiro é a bola do pé.
			var back := maxf(-foot.way, 0.0)
			var size := clampf(foot.far / (0.32 * m.leg), 0.35, 1.35)
			var most := deg_to_rad(lerpf(13.0, 11.0, back) if ahead else lerpf(26.0, 15.0, back)) * size
			var when := lerpf(lerpf(0.46, 0.30, maxf(foot.way, 0.0)), 0.72, back)
			var land := deg_to_rad(1.0 + 3.0 * back if ahead else s.manner.heel + 3.0)
			foot.heel = lerpf(foot.from_heel, land, smoothstep(0.12, 0.95, k))
			foot.heel += maxf(0.0, most - 0.6 * foot.from_heel) * smoothstep(0.0, when, k) * (1.0 - smoothstep(when, 1.0, k))
			foot.heel_v = 0.0
			if k >= 1.0:
				foot.air = false
				foot.swept = false
				foot.ball = flat(foot.to)
				foot.yaw = foot.to_yaw
				foot.down = 0.0
			continue
		foot.down += dt
		foot.ball.y = 0.0
		var turn := angle_difference(foot.yaw, home)
		if not foot.turning and absf(turn) > deg_to_rad(15.0) and foot.down > 0.05:
			foot.turning = true
		if foot.turning:
			var most := deg_to_rad(330.0) * dt
			foot.yaw += clampf(turn * (1.0 - exp(-dt * 13.0)), -most, most)
			if absf(turn) < deg_to_rad(3.0):
				foot.turning = false
		# O calcanhar: o da escola, o que o balanço pede, o do giro na bola e o que o tornozelo não dobra.
		var bob := s.manner.hop * (1.0 - s.tired) * (0.5 - 0.5 * cos(b.beat)) * (1.0 - smoothstep(0.5, 2.5, b.aim_v.length()))
		var want := deg_to_rad((0.0 if ahead else s.manner.heel) + 8.0 * bob)
		if foot.turning:
			want = maxf(want, deg_to_rad(7.0))
		if b.ready == n:
			# O calcanhar sai antes do pé.
			want += deg_to_rad(3.0 if ahead else 9.0)
		if b.points.size() == LooseBody.COUNT:
			var shin := b.points[KN + n] - b.points[AN + n]
			var over := atan2(shin.dot(heading(foot.yaw)), maxf(shin.y, 0.01)) - deg_to_rad(DORSI)
			want = maxf(want, over)
		var heel := spring(Vector2(foot.heel, foot.heel_v), clampf(want, 0.0, deg_to_rad(46.0)), 20.0, dt)
		foot.heel = maxf(heel.x, 0.0)
		foot.heel_v = heel.y


## Bacia, tronco e mãos: molas em cima dos pés.
func _trunk(b: Body, s: Scene, dt: float) -> void:
	var m := s.build
	var w := s.manner
	var hand := 1.0 if b.lead == 1 else -1.0
	var f := heading(b.face)
	var r := f.cross(Vector3.UP)
	var t := b.clock * w.pace
	b.beat += dt * TAU * (1.95 + 0.25 * wave(b.clock * 0.7, s.salt + 2.0)) * w.pace
	# A bacia vai com os pés: se eles ainda não giraram, ela espera por eles.
	var lag := 0.0
	for n in 2:
		var ahead := n == b.lead
		lag += angle_difference(b.face - hand * deg_to_rad(w.front if ahead else w.rear), b.feet[n].yaw) * 0.5
	var turn := b.face - hand * deg_to_rad(w.blade) + clampf(lag, -0.6, 0.6) * 0.45
	var reach := 0.0
	for n in 2:
		var foot := b.feet[n]
		if foot.air:
			# A perna que vai leva o lado dela da bacia.
			reach += flat(foot.to - foot.from).dot(f) / m.leg * sin(PI * clampf(foot.clock / foot.span, 0.0, 1.0)) * (1.0 if n == 0 else -1.0) * 0.20
	b.hips = spring_angle(b.hips, turn + reach, 11.0, dt)
	var tip := 0.0
	for n in 2:
		if b.feet[n].air:
			tip += deg_to_rad(3.2) * sin(PI * clampf(b.feet[n].clock / b.feet[n].span, 0.0, 1.0)) * (-1.0 if n == 0 else 1.0)
	b.tilt = spring(b.tilt, tip + deg_to_rad(0.5) * wave(t * 1.1, s.salt + 8.0), 13.0, dt)
	# O peito segue o outro; a bacia fica um pouco para trás nele.
	var chest := b.face - hand * deg_to_rad(w.blade + w.chest) + clampf(lag, -0.5, 0.5) * 0.20 - reach * 0.7
	chest += deg_to_rad(0.9) * wave(t * 1.5, s.salt + 6.0) + s.twist
	b.ribs = spring_angle(b.ribs, chest, lerpf(10.0, 20.0, s.quick), dt)
	var lean := w.lean + 5.0 * s.tired + 9.0 * s.brace + 5.0 * s.cover + 7.0 * s.ribs - 3.0 * s.far * clampf(w.lean / 11.0, 0.3, 1.2)
	lean += rad_to_deg(atan(b.acc.dot(f) / (GRAVITY * s.u))) * 0.42 + 0.6 * wave(t * 1.2, s.salt + 1.0) + 9.0 * s.dazed * (0.6 + 0.4 * wave(t * 2.0, s.salt + 3.0))
	lean += -24.0 * s.slip.y + 6.0 * s.slip.z + rad_to_deg(s.tilt)
	var brisk := lerpf(9.5, 21.0, s.quick)
	b.pitch = spring(b.pitch, deg_to_rad(lean), brisk, dt)
	var bow := -rad_to_deg(atan(b.acc.dot(r) / (GRAVITY * s.u))) * -0.30 + 0.5 * wave(t * 0.9, s.salt + 5.0) + 8.0 * s.dazed * wave(t * 1.6, s.salt + 9.0) + 21.0 * s.slip.x
	b.side = spring(b.side, deg_to_rad(bow), brisk, dt)
	# Altura: a da escola, menos o que a passada, o cansaço e a defesa pedem, e nunca acima do que as pernas alcançam.
	var tall := w.tall * m.leg
	tall -= (0.055 * s.brace + 0.022 * s.cover + 0.032 * s.ribs + 0.10 * s.slip.z + 0.015 * s.tired + 0.035 * s.dazed * (1.0 + wave(t * 1.9, s.salt))) * m.leg
	tall -= (0.014 * smoothstep(1.0, 5.0, b.aim_v.length()) + s.dip) * m.leg
	tall += 0.012 * s.far * m.leg
	var bounce := w.hop * (1.0 - 0.8 * s.tired) * (1.0 - smoothstep(0.6, 3.0, b.aim_v.length()))
	tall += (0.5 - 0.5 * cos(b.beat) - 0.6) * 0.026 * bounce * m.leg
	var top := _ceiling(b, s, REACH)
	tall = minf(tall, maxf(top, tall - SINK * m.leg))
	b.high = spring(b.high, maxf(tall, 0.58 * m.leg), lerpf(15.0, 22.0, s.quick), dt)
	b.vault = spring(b.vault, minf(_vault(b, s) * m.leg, maxf(0.0, top - b.high.x)), 30.0, dt)
	for n in 2:
		var post := _post(b, s, n)
		# A mão tem peso: quando o corpo arranca ela fica um instante para trás.
		var drag := b.neck_v
		var goal := post - Vector3(drag.dot(f), drag.y, drag.dot(r) * (1.0 if n == 0 else -1.0)) * 0.018
		var stiff := lerpf(lerpf(13.5, 10.0, s.tired), 29.0, maxf(s.quick, s.hold[n].w * 0.5))
		for axis in 3:
			var one := spring(Vector2(b.hand[n][axis], b.hand_v[n][axis]), goal[axis], stiff, dt)
			b.hand[n][axis] = one.x
			b.hand_v[n][axis] = one.y


## Quanto a passada levanta ou afunda a bacia agora, em pernas. A bacia de ninguém anda em trilho: no passo gravado ela afunda
## antes de o pé sair, sobe enquanto uma perna só carrega o corpo e afunda de novo quando o pé pisa, 4 cm para cada lado.
static func _vault(b: Body, s: Scene) -> float:
	var n := b.last_step
	for k in 2:
		if b.feet[k].air:
			n = k
	if n < 0 and b.ready < 0:
		return 0.0
	var phase := -0.35
	var size := 0.25
	if n >= 0:
		var foot := b.feet[n]
		size = foot.far / s.build.leg
		if foot.air:
			# A mola da bacia atrasa três centésimos: o perfil sai na frente dela.
			phase = (foot.clock + 0.030) / foot.span
		elif b.ready < 0:
			phase = 1.0 + (foot.down + 0.030) / foot.span
	var amp := (0.019 + 0.052 * clampf(size, 0.0, 0.60)) * (0.80 + 0.45 * s.manner.hop) * (1.0 - 0.35 * s.tired) * (1.0 - s.check)
	if phase <= 1.30:
		return amp * cos(PI * (phase - 0.5) / 0.8)
	return -amp * exp(-(phase - 1.30) * 1.5)


## Onde o punho `n` quer estar, a partir da cabeça: para a frente, para cima e para o lado dele.
static func _post(b: Body, s: Scene, n: int) -> Vector3:
	var w := s.manner
	var ahead := n == b.lead
	var out := w.lead_hand if ahead else w.rear_hand
	var t := b.clock * w.pace
	out.y -= (0.62 if ahead else 0.34) * s.far + (0.30 if ahead else 0.22) * s.tired
	out.x += (0.05 if ahead else -0.02) * s.far
	# A mão da frente não para: mede, provoca, pede espaço.
	var play := (0.11 if ahead else 0.045) * (1.0 - 0.5 * s.tired) * (1.0 - s.cover)
	out += Vector3(wave(t * 2.3, s.salt + 20.0 + n), wave(t * 2.0, s.salt + 31.0 + n) * 0.8, wave(t * 1.6, s.salt + 43.0 + n) * 0.55) * play
	out.x += 0.72 * s.probe if ahead else 0.0
	if s.cover > 0.0:
		out = out.lerp(Vector3(0.46, -0.05, 0.44), s.cover)
	if s.ribs > 0.0:
		out = out.lerp(Vector3(0.52, -0.62, 0.36), s.ribs)
	if s.brace > 0.0:
		out = out.lerp(Vector3(1.05, -1.25, 0.30) if ahead else Vector3(0.82, -1.15, 0.34), s.brace * 0.85)
	var own := s.hold[n]
	if own.w > 0.0:
		out = out.lerp(Vector3(own.x, own.y, own.z), own.w)
	return out * s.u


## A bacia, a partir do peso: o tronco inclinado para a frente leva peso com ele, e a bacia fica para trás.
static func _hip_at(b: Body, s: Scene) -> Vector3:
	var lean := _spine(b) * s.build.trunk
	return Vector3(b.com.x, b.high.x + b.vault.x, b.com.z) - flat(lean) * SHARE


static func _spine(b: Body) -> Vector3:
	var f := heading(b.face)
	var r := f.cross(Vector3.UP)
	return (Vector3.UP + f * tan(clampf(b.pitch.x + _felt(b, Sway.LEAN), -0.6, 1.1)) + r * tan(clampf(b.side.x + _felt(b, Sway.SIDE), -0.6, 0.6))).normalized()


static func _ankle(foot: Foot, u: float, heel: float) -> Vector3:
	return foot.ball - heading(foot.yaw) * Flow.FOOT * u * cos(heel) + Vector3.UP * Flow.FOOT * u * sin(heel)


## A maior altura da bacia em que as pernas que estão na lona ainda alcançam os pés.
static func _ceiling(b: Body, s: Scene, reach: float) -> float:
	var m := s.build
	var hip := _hip_at(b, s)
	var z := heading(b.hips.x + _felt(b, Sway.HIP_YAW)).cross(Vector3.UP)
	var out := INF
	for n in 2:
		var foot := b.feet[n]
		if foot.air:
			continue
		var socket := flat(hip) + z * m.half * (1.0 if n == 0 else -1.0)
		var ankle := _ankle(foot, s.u, maxf(foot.heel, deg_to_rad(30.0) if n != b.lead else deg_to_rad(16.0)))
		var gap := flat(ankle - socket).length()
		var most := reach * m.leg
		out = minf(out, ankle.y + sqrt(maxf(0.25 * most * most, most * most - gap * gap)))
	return out


## Cotovelo ou joelho entre `a` e `c`, dobrado para `pole`; devolve a junta e a ponta, que recua se a distância é demais.
static func limb(a: Vector3, c: Vector3, pole: Vector3, one: float, two: float) -> Array[Vector3]:
	var ray := c - a
	var size := ray.length()
	var d := ray / size if size > 0.0001 else Vector3.DOWN
	var far := clampf(size, absf(one - two) + 0.02 * (one + two), (one + two) * 0.9985)
	var along := (far * far + one * one - two * two) / (2.0 * far)
	var high := sqrt(maxf(0.0, one * one - along * along))
	var n := pole - d * pole.dot(d)
	n = n.normalized() if n.length_squared() > 0.000001 else d.cross(Vector3.BACK if absf(d.z) < 0.8 else Vector3.RIGHT).normalized()
	return [a + d * along + n * high, a + d * far]


## Os 17 pontos.
func _shape(b: Body, s: Scene, dt: float) -> Pose:
	var m := s.build
	var u := s.u
	var out := Pose.new()
	var at := PackedVector3Array()
	at.resize(LooseBody.COUNT)
	var f := heading(b.face)
	var r := f.cross(Vector3.UP)
	# A perna que apoia não estica além dela: sobra primeiro para o sobe e desce do passo.
	var over := b.high.x + b.vault.x - _ceiling(b, s, 0.9965)
	if over > 0.0:
		b.vault.x -= over
		b.vault.y = minf(b.vault.y, 0.0)
	var hip := _hip_at(b, s)
	at[HIP] = hip
	var spine := _spine(b)
	# A bacia encaixa um pouco à frente; a coluna faz o resto da curva.
	var hips := heading(b.hips.x + _felt(b, Sway.HIP_YAW))
	var hz := hips.cross(Vector3.UP)
	hz = (hz + Vector3.UP * tan(b.tilt.x - _felt(b, Sway.HIP_ROLL))).normalized()
	var pel := (Vector3.UP * 0.55 + spine * 0.45).normalized()
	pel = (pel - hz * hz.dot(pel)).normalized()
	out.pel = pel
	for n in 2:
		at[HP + n] = hip + hz * m.half * (1.0 if n == 0 else -1.0)
	at[NECK] = hip + spine * m.trunk
	var ribs := heading(b.ribs.x + _felt(b, Sway.RIB_YAW))
	var cz := ribs.cross(Vector3.UP)
	# O peito inclina mais que a linha da coluna, e acompanha um terço da queda da bacia.
	var che := (spine + (spine - Vector3.UP) * 0.35).normalized()
	cz = (cz - che * che.dot(cz)).normalized()
	out.che = che
	var chest := Basis(che.cross(cz), che, cz)
	for n in 2:
		var shrug := Vector3(0.05 if n == b.lead else 0.0, 0.05 + 0.05 * s.cover, 0.0) * u * (1.0 - 0.7 * s.tired)
		at[SH + n] = at[NECK] + chest * (m.shoulder[n] + shrug)
	# Queixo para dentro, testa no adversário: a cabeça vai à frente da linha do peito e não balança com ele.
	var crown := s.crown + Vector3(_felt(b, Sway.HEAD_YAW), _felt(b, Sway.HEAD_ROLL), _felt(b, Sway.HEAD_NOD) * 0.6)
	var nod := (Vector3.UP * 0.74 + che * 0.18 + f * (0.25 + 0.08 * s.cover + 0.45 * s.chin + 0.35 * crown.z) + r * (sin(b.side.x + _felt(b, Sway.SIDE)) * 0.20 + 0.55 * crown.y)).normalized()
	at[HEAD] = at[NECK] + nod * m.stalk
	out.turn = Vector3.UP * crown.x - r * (crown.z * 0.9 + s.chin * 0.6) + f * crown.y * 0.9
	if dt > 0.0:
		var v := (at[NECK] - b.neck) / dt if b.neck != Vector3.ZERO else Vector3.ZERO
		b.neck_v = b.neck_v.lerp(v.limit_length(14.0), 1.0 - exp(-dt / 0.045))
		b.neck = at[NECK]
	# Pernas.
	for n in 2:
		var foot := b.feet[n]
		var sign := 1.0 if n == 0 else -1.0
		var d := heading(foot.yaw)
		var heel := foot.heel
		var ankle := _ankle(foot, u, heel)
		var socket := at[HP + n]
		# A perna que não alcança levanta o calcanhar; só depois disso o pé no ar encurta o passo.
		for k in 9:
			if socket.distance_to(ankle) <= 0.9955 * m.leg or heel > TIPTOE:
				break
			heel += 0.10
			ankle = _ankle(foot, u, heel)
		if not foot.air and heel > foot.heel:
			foot.heel = heel
		var toe := foot.ball
		if socket.distance_to(ankle) > 0.9985 * m.leg and foot.air:
			var pull := ankle - (socket + socket.direction_to(ankle) * 0.9985 * m.leg)
			ankle -= pull
			toe -= pull
		# O joelho vai por cima dos dedos, com a perna de trás fechando um pouco para o adversário.
		var pole := d * 0.72 + hips * 0.22 + f * (0.30 if n != b.lead else 0.10) + hz * sign * 0.07
		var bent := limb(socket, ankle, pole, m.thigh, m.shin)
		at[KN + n] = bent[0]
		at[AN + n] = bent[1]
		at[TO + n] = toe + (bent[1] - ankle)
		if s.check > 0.0 and n == b.lead:
			_raise(at, n, smoothstep(0.0, 1.0, s.check), f, r * sign, m)
	# Braços.
	for n in 2:
		var sign := 1.0 if n == 0 else -1.0
		var h := b.hand[n]
		if b.breath != null:
			h += b.breath.hand(Sway.FRONT if n == b.lead else Sway.REAR) * b.life * 0.55 * m.leg
		var wrist := at[HEAD] + f * h.x + Vector3.UP * h.y + r * sign * h.z
		var pole := Vector3.DOWN * (1.0 - 0.25 * s.cover) + r * sign * (0.42 - 0.20 * s.cover) - f * 0.18 + f * 0.55 * s.cover
		var bent := limb(at[SH + n], wrist, pole, m.upper, m.fore)
		at[EL + n] = bent[0]
		at[WR + n] = bent[1]
	out.at = at
	out.gaze = (at[HEAD].direction_to(s.eyes) - Vector3.UP * 0.10).normalized()
	out.palms = Vector2(0.16, 0.16) + (Vector2(0.10, 0.0) if b.lead == 0 else Vector2(0.0, 0.10)) * (1.0 - s.quick)
	return out


## O joelho da frente na altura da cintura, aberto, com a canela descendo na frente do corpo e a ponta do pé para baixo.
static func _raise(at: PackedVector3Array, n: int, w: float, f: Vector3, out: Vector3, m: Flow.Build) -> void:
	var socket := at[HP + n]
	var thigh := (f * 0.86 + out * 0.42 - Vector3.UP * 0.16).normalized()
	var knee := socket + at[HP + n].direction_to(at[KN + n]).slerp(thigh, w).normalized() * m.thigh
	var shin := (Vector3.DOWN * 0.97 + f * 0.10 - out * 0.16).normalized()
	var ankle := knee + at[KN + n].direction_to(at[AN + n]).slerp(shin, w).normalized() * m.shin
	var sole := at[AN + n].direction_to(at[TO + n]).slerp((Vector3.DOWN * 0.62 + f * 0.78).normalized(), w).normalized()
	at[KN + n] = knee
	at[AN + n] = ankle
	at[TO + n] = ankle + sole * m.foot
