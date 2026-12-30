extends RefCounted
## Altura de base, altura da mão dianteira, alcance da mão e balanço
## vertical. A altura usa o sentido positivo para baixo da tela.
const STANCE := {
	"mma": Vector4(0.036, -0.062, 0.071, 0.051),
	"boxe": Vector4(0.065, -0.18, 0.015, 0.087),
	"thai": Vector4(-0.052, -0.235, 0.118, 0.031),
	"kick": Vector4(0.022, -0.107, 0.133, 0.074),
	"dutch": Vector4(0.058, -0.207, -0.145, 0.052),
	"kyokushin": Vector4(0.06, -0.129, -0.11, 0.038),
	"karate": Vector4(0.01, 0.037, 0.231, 0.111),
	"tkd": Vector4(-0.047, 0.084, 0.162, 0.139),
	"capoeira": Vector4(0.126, 0.027, 0.092, 0.163),
	"judo": Vector4(0.079, -0.03, 0.172, 0.039),
	"greco": Vector4(0.08, -0.016, 0.146, 0.057),
	"sumo": Vector4(0.19, 0.17, 0.115, 0.03),
	"sambo": Vector4(0.11, 0.06, 0.117, 0.047),
	"bjj": Vector4(0.155, 0.075, 0.136, 0.041),
	"wrestler": Vector4(0.17, 0.132, 0.175, 0.069),
}


## Onde as luvas descansam em cada escola depois de liberar os olhos: mão da frente (à frente,
## para baixo) e mão de trás (para baixo), em alturas de cabeça. O boxeador cola as mãos no rosto,
## o caratê solta a da frente na linha do peito e o lutador de quedas leva as duas ao caminho das
## pernas do rival.
const HOME := {
	"boxe": Vector3(-0.55, 0.0, 0.0),
	"dutch": Vector3(-0.16, 0.0, 0.0),
	"kyokushin": Vector3(-0.08, 0.05, 0.10),
	"thai": Vector3(0.40, 0.0, 0.0),
	"karate": Vector3(0.42, 1.90, 1.05),
	"tkd": Vector3(0.06, 2.00, 0.80),
	"capoeira": Vector3(0.10, 0.50, 0.62),
	"wrestler": Vector3(0.24, 1.35, 1.20),
	"greco": Vector3(0.16, 0.44, 0.40),
	"sumo": Vector3(0.18, 0.60, 0.58),
	"sambo": Vector3(0.12, 0.26, 0.12),
	"judo": Vector3(0.20, 0.24, 0.24),
	"bjj": Vector3(0.18, 0.22, 0.18),
}


static func home(r: Rig2D) -> Vector3:
	return HOME.get(r.family(), Vector3.ZERO) * (0.5 if r.guard.begins_with("mma_") else 1.0)


static func stance(r: Rig2D) -> Vector4:
	var family := r.family()
	var initial: Vector4 = STANCE.get(family, STANCE.mma)
	if r.guard.begins_with("mma_"):
		initial = STANCE.mma.lerp(initial, 0.5)
	if r.style_motion.blend > 0.0 and r.style_motion.secondary != "":
		var other := Rig2D._guard_for(r.style_motion.secondary)
		initial = initial.lerp(STANCE.get(other, STANCE.mma), r.style_motion.blend)
	return initial


## O tempo da passada desacelera com o esforço. Reprises antigas usam
## o relógio da pose como antes, sem avançar com a câmera.
static func phase(r: Rig2D, i: int, cue: Dictionary, clock: float) -> float:
	var progress := float(cue.rhythm[i]) if cue.has("rhythm") else clock*float(r.manner.tempo)
	return progress*5.9 + float(r.manner.phase)


## Pela distância entre quadris e pelo último gesto que o adversário
## já iniciou, estimar o espaço para medir com a mão da frente. A guarda
## responde à ameaça antes de saber se a ação vai conectar.
## x = abertura, y = transferência para a frente, z = pressão, w = fadiga.
static func read(r: Rig2D, foe: Rig2D, cue: Dictionary, i: int, cycle: float) -> Vector4:
	var gap := absf(foe.px-r.px)/maxf(0.56,0.5*(r.height_k+foe.height_k))
	var pressure := 1.0-smoothstep(3.31,5.92,gap)
	if cue.has("read_a"):
		var guard: Vector4 = cue.read_a if i == 0 else cue.read_b
		# Quem gira na lona pode estar perto no enquadramento e ainda
		# longe no espaço. Braços longos exigem mais folga para medir.
		var depth := float(foe.pose.get("orbit",0.0)) - float(r.pose.get("orbit",0.0))
		var span := maxf(0.56,0.5*(r.height_k*r.reach_k+foe.height_k*foe.reach_k))
		var real_gap := Vector2(foe.px-r.px,depth).length()/span
		pressure = 1.0-smoothstep(3.92,6.26,real_gap)
		# Com o rival entrando, não estender a mão de medição através
		# da guarda dele, nem após uma pancada recente na cabeça.
		pressure = maxf(pressure, maxf(guard.x*0.87, guard.y))
	var advancing := 0.0
	if cue.get("type") == "golpe" and i != cue.get("side"):
		var at := float(cue.at)
		var p := float(cue.p)
		advancing = smoothstep(0.088,at*0.818,p)*(1.0-smoothstep(at,at+0.284,p))
		pressure = maxf(pressure,advancing)
	var tire := clampf(0.79*r.winded+0.41*r.effort+0.23*r.guard_load,0.0,1.0)
	var swing := sin(cycle*0.53)
	var measure := fposmod(cycle*0.073,1.0)
	var jab := smoothstep(0.14,0.229,measure)*(1.0-smoothstep(0.229,0.411,measure))
	# Com bases opostas as luvas da frente disputam o mesmo corredor.
	# Aproximar a mão para o toque só quando houver alcance e tempo.
	if cue.has("read_a") and r.southpaw != foe.southpaw and not cue.get("type") in ["queda", "clinch"]:
		var lead := clampf(0.5 + 2.1 * (r.reach_k - foe.reach_k), 0.08, 0.92)
		var window := 1.0 - smoothstep(5.72, 7.31, gap)
		var tap := smoothstep(0.51,0.62,measure) * (1.0 - smoothstep(0.64,0.76,measure))
		jab += (0.23 + 0.41 * lead) * tap * window
	var room := (1.0-pressure)*(1.0-tire*0.72)
	return Vector4(jab*room,(swing*0.069+jab*0.122)*room - advancing*0.085,pressure,tire)


## O passo, o ombro e a luva usam o mesmo relógio. O ator da medição
## vem da simulação, inclusive na reprise. Uma sondagem sem ataque no
## intervalo usa a fase da passada que o palco já resolveu.
## x = peso, y = fração do alcance, z = altura sob os olhos, w = mira lateral.
static func range_hand(r: Rig2D, foe: Rig2D, cue: Dictionary, i: int) -> Vector4:
	var explicit := bool(cue.get("measure",false))
	var amount := 0.0
	var family := r.family()
	var post := family in ["thai","kick","karate","tkd"]
	if explicit and int(cue.side)==i:
		var p := float(cue.p)
		# O pé da frente já avança quando o cotovelo abre. Para
		# medir, sustentar a luva e só depois trazê-la ao queixo.
		amount = smoothstep(0.05,0.44 if post else 0.38,p)
		amount *= 1.0 - smoothstep(0.62 if post else 0.52,0.97,p)
	elif cue.has("survey"):
		amount = maxf(0.0,float(cue.survey)*(1.0 if i==0 else -1.0))
		if cue.has("read_a"):
			var guard: Vector4 = cue.read_a if i==0 else cue.read_b
			amount *= (1.0-maxf(guard.x,guard.y))*0.69
	if amount < 0.001:
		return Vector4.ZERO
	var depth := float(foe.pose.get("orbit",0.0))-float(r.pose.get("orbit",0.0))
	var line := Vector2(foe.px-r.px,depth)
	var gap := line.length()/maxf(0.50,r.height_k)
	# A luva nunca busca o centro da cabeça. À curta o cotovelo
	# fica mais dobrado, ainda mais em bases abertas (mãos na mesma linha).
	var room := gap-1.95-foe.height_k/float(r.height_k)*(0.51 if foe.southpaw==r.southpaw else 0.75)
	var span := (r.upper_arm+r.forearm)*r.reach_k
	var tired := clampf(r.winded+0.44*r.guard_load,0.0,1.0)
	var extent := (0.927 if post else 0.889)-0.058*tired
	var reach := clampf(room/span,0.52,extent)
	var aim := clampf(0.29+5.9*(1.0-foe.height_k/r.height_k),0.05,0.82)
	var side := line.normalized().y*reach*span
	return Vector4(amount*smoothstep(3.31,4.48,gap),reach,aim+0.12*tired,side)
