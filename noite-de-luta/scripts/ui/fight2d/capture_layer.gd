extends RefCounted
## Captura de movimento de gente de verdade na luta 3D. O cérebro da luta continua dono dos pés, da
## distância, do instante do contato e do resultado; daqui saem o tronco, o balanço da guarda e o
## caminho dos braços, gravados com boxeadores e lutadores (Carnegie Mellon, ver tools/captura).
## Cada quadro guarda direções de osso no eixo do atleta (frente, cima, direita), sempre com a
## esquerda na frente: o canhoto recebe o espelho e cada corpo aplica o próprio comprimento.
## Pontos do corpo solto numa gravação (`loose_body_3d.gd`).
const VideoMotion := preload("res://scripts/ui/fight2d/video_motion.gd")
const BODY := 17
const PATH := "res://data/corpo3d/captura.bin"
const HitInertia := preload("res://scripts/ui/fight2d/hit_inertia.gd")
const Footwork := preload("res://scripts/ui/fight2d/footwork_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const GuardPlay := preload("res://scripts/ui/fight2d/guard_play.gd")

enum { HIP, HIP_F, HIP_U, CHEST_F, CHEST_U, HEAD_F, HEAD_U, NECK, R_UP, R_FORE, L_UP, L_FORE, R_THIGH, R_SHIN, R_FOOT, R_ANKLE, L_THIGH, L_SHIN, L_FOOT, L_ANKLE, ADVANCE }
const AT := [0, 3, 6, 9, 12, 15, 18, 21, 27, 30, 39, 42, 48, 51, 54, 57, 60, 63, 66, 69]
const UPPER := 12
## Do meio da bacia gravada até a altura da cabeça do fêmur, em pernas.
const SOCKET := 0.10
## Inclinação comum da guarda em pé no MMA, em graus. `lean` de cada escola soma ou tira daqui.
const PLUMB := 2.0
## Quanto o tronco ainda se curva à frente quando ninguém bate, em graus. Quem ataca e quem vai receber se
## endireita (`_hunch`): curvado, o alvo ficaria perto demais e o soco reto chegaria com o braço dobrado.
const HUNCH := 5.0
## Graus de encaixe da bacia na guarda.
const TILT := 9.0
## Até onde o tronco pende para a frente no soco no corpo, em graus.
const LOW_LEAN := 24.0
## Queixo guardado: quanto a cabeça avança (alturas de cabeça) e quanto o pescoço some entre os ombros.
const TUCK := Vector2(0.08, 0.05)
## Distância entre os dois quadris, em alturas de cabeça, em que a guarda está toda armada e em que está
## solta. Nas lutas do UFC a luva passa a maior parte do tempo abaixo do ombro.
const RELAX := Vector2(3.5, 5.3)
## Quanto cada mão desce fora do alcance, em U: a da frente e a de trás. Nas lutas medidas em vídeo as mãos ficam, longe, quase na
## linha da cintura; aqui param no peito, porque o atleta do jogo volta a ser atacado mais cedo.
const DROP := Vector2(1.55, 0.95)

## Guarda de cada escola: trechos gravados, inclinação do tronco, perfil do corpo e onde as mãos
## moram em relação às da gravação (frente, cima, fora), em alturas de cabeça.
const STYLES := {
	"mma": {"idle": ["solto_b", "boxe_b"], "lean": 0.0, "blade": 0.0, "lead": Vector3(0.10, -0.04, 0.0), "rear": Vector3(0.02, 0.0, 0.0), "speed": 1.0},
	"boxe": {"idle": ["boxe_a", "boxe_c"], "lean": 1.0, "blade": 5.0, "lead": Vector3(0.0, 0.0, 0.0), "rear": Vector3(0.0, 0.06, 0.0), "speed": 1.05},
	"thai": {"idle": ["firme_a", "firme_b"], "lean": -5.0, "blade": -16.0, "lead": Vector3(0.24, 0.30, 0.04), "rear": Vector3(0.16, 0.24, 0.08), "speed": 0.92},
	"kick": {"idle": ["solto_a", "boxe_c"], "lean": -1.0, "blade": 0.0, "lead": Vector3(0.05, 0.12, 0.0), "rear": Vector3(0.0, 0.08, 0.0), "speed": 1.05},
	"dutch": {"idle": ["boxe_c", "solto_a"], "lean": 3.0, "blade": -5.0, "lead": Vector3(-0.05, 0.18, -0.03), "rear": Vector3(-0.02, 0.14, -0.03), "speed": 1.0},
	"kyokushin": {"idle": ["firme_a"], "lean": 0.0, "blade": -18.0, "lead": Vector3(-0.05, 0.22, 0.12), "rear": Vector3(-0.05, 0.20, 0.14), "speed": 0.9},
	"karate": {"idle": ["solto_a", "firme_b"], "lean": -4.0, "blade": 18.0, "lead": Vector3(0.55, -0.62, 0.0), "rear": Vector3(0.18, -0.72, 0.0), "speed": 1.25},
	"tkd": {"idle": ["solto_a"], "lean": -4.0, "blade": 20.0, "lead": Vector3(0.10, -1.15, 0.10), "rear": Vector3(0.10, -0.52, 0.0), "speed": 1.3},
	"capoeira": {"idle": ["solto_a", "baixo_a"], "lean": 6.0, "blade": 4.0, "lead": Vector3(0.20, -0.55, 0.10), "rear": Vector3(0.15, -0.95, 0.20), "speed": 1.2},
	"wrestler": {"idle": ["baixo_a", "baixo_b"], "lean": 9.0, "blade": -10.0, "lead": Vector3(0.46, -0.25, 0.02), "rear": Vector3(0.32, -0.20, 0.04), "speed": 0.95},
	"greco": {"idle": ["baixo_a"], "lean": 5.0, "blade": -20.0, "lead": Vector3(0.40, -0.40, 0.08), "rear": Vector3(0.40, -0.40, 0.08), "speed": 0.85},
	"judo": {"idle": ["firme_b", "baixo_a"], "lean": 0.0, "blade": -10.0, "lead": Vector3(0.60, -0.16, 0.03), "rear": Vector3(0.42, -0.28, 0.05), "speed": 0.85},
	"sambo": {"idle": ["baixo_b", "boxe_b"], "lean": 4.0, "blade": -4.0, "lead": Vector3(0.32, -0.20, 0.0), "rear": Vector3(0.08, -0.06, 0.0), "speed": 0.95},
	"sumo": {"idle": ["baixo_a"], "lean": 14.0, "blade": -24.0, "lead": Vector3(0.42, -0.62, 0.10), "rear": Vector3(0.42, -0.62, 0.10), "speed": 0.75},
	"bjj": {"idle": ["firme_b", "solto_a"], "lean": 4.0, "blade": -5.0, "lead": Vector3(0.48, -0.10, 0.02), "rear": Vector3(0.32, -0.12, 0.05), "speed": 0.88},
}

## Guarda de quem todo mundo reconhece, por cima da escola dele: o que muda é só o que se vê na
## transmissão (altura das mãos, quanto mostra o peito, inclinação e ritmo).
const OWN := {
	"ilia-topuria": {"idle": ["boxe_a", "boxe_b"], "lean": 4.0, "blade": 2.0, "lead": Vector3(-0.04, 0.10, -0.04), "rear": Vector3(-0.02, 0.10, -0.04), "speed": 0.96},
	"max-holloway": {"idle": ["solto_b", "boxe_c"], "lean": -3.0, "blade": 6.0, "lead": Vector3(0.16, -0.26, 0.02), "rear": Vector3(0.05, -0.10, 0.04), "speed": 1.22},
	"alex-pereira": {"idle": ["firme_a"], "lean": -4.0, "blade": -8.0, "lead": Vector3(0.36, -0.22, 0.02), "rear": Vector3(0.02, 0.06, 0.02), "speed": 0.72},
	"israel-adesanya": {"idle": ["solto_a", "firme_b"], "lean": -6.0, "blade": 10.0, "lead": Vector3(0.28, -0.66, 0.05), "rear": Vector3(0.05, -0.24, 0.02), "speed": 1.05},
	"conor-mcgregor": {"idle": ["solto_a"], "lean": -5.0, "blade": 22.0, "lead": Vector3(0.62, -0.42, 0.0), "rear": Vector3(0.12, -0.46, 0.0), "speed": 1.12},
	"jon-jones": {"idle": ["firme_b", "solto_a"], "lean": 2.0, "blade": 4.0, "lead": Vector3(0.85, 0.02, 0.0), "rear": Vector3(0.22, -0.18, 0.06), "speed": 0.82},
	"islam-makhachev": {"idle": ["firme_a", "boxe_b"], "lean": 0.0, "blade": -2.0, "lead": Vector3(0.34, -0.04, 0.0), "rear": Vector3(0.04, 0.04, 0.0), "speed": 0.9},
	"sean-omalley": {"idle": ["solto_a", "solto_b"], "lean": -4.0, "blade": 18.0, "lead": Vector3(0.30, -0.72, 0.06), "rear": Vector3(0.08, -0.34, 0.0), "speed": 1.28},
	"charles-oliveira": {"idle": ["firme_b", "boxe_b"], "lean": -2.0, "blade": -14.0, "lead": Vector3(0.26, 0.20, 0.02), "rear": Vector3(0.14, 0.18, 0.05), "speed": 0.98},
	"dustin-poirier": {"idle": ["boxe_b", "boxe_a"], "lean": 3.0, "blade": 4.0, "lead": Vector3(-0.02, 0.14, -0.05), "rear": Vector3(-0.04, 0.12, -0.05), "speed": 0.98},
	"justin-gaethje": {"idle": ["boxe_c", "baixo_b"], "lean": 6.0, "blade": -14.0, "lead": Vector3(-0.06, 0.18, -0.06), "rear": Vector3(-0.06, 0.18, -0.06), "speed": 1.08},
	"merab-dvalishvili": {"idle": ["solto_b", "baixo_b"], "lean": 5.0, "blade": 0.0, "lead": Vector3(0.30, -0.52, 0.04), "rear": Vector3(0.20, -0.40, 0.04), "speed": 1.35},
	"khamzat-chimaev": {"idle": ["baixo_a", "boxe_b"], "lean": 7.0, "blade": -8.0, "lead": Vector3(0.36, -0.34, 0.02), "rear": Vector3(0.20, -0.22, 0.02), "speed": 1.05},
	"dricus-du-plessis": {"idle": ["firme_b", "solto_b"], "lean": 2.0, "blade": -12.0, "lead": Vector3(0.38, -0.36, 0.08), "rear": Vector3(0.20, -0.34, 0.12), "speed": 0.98},
	"sean-strickland": {"idle": ["firme_a"], "lean": -9.0, "blade": 14.0, "lead": Vector3(0.10, -0.66, -0.16), "rear": Vector3(0.18, 0.02, -0.08), "speed": 0.92},
	"tom-aspinall": {"idle": ["boxe_c", "solto_b"], "lean": 0.0, "blade": 4.0, "lead": Vector3(0.14, -0.20, 0.0), "rear": Vector3(0.02, 0.0, 0.0), "speed": 1.15},
	"ciryl-gane": {"idle": ["solto_a", "solto_b"], "lean": -4.0, "blade": 10.0, "lead": Vector3(0.32, -0.46, 0.04), "rear": Vector3(0.10, -0.22, 0.0), "speed": 1.15},
	"leon-edwards": {"idle": ["boxe_c", "firme_b"], "lean": -1.0, "blade": 8.0, "lead": Vector3(0.30, 0.02, 0.0), "rear": Vector3(0.02, 0.06, 0.0), "speed": 0.96},
	"kamaru-usman": {"idle": ["boxe_b", "firme_a"], "lean": 2.0, "blade": 0.0, "lead": Vector3(0.24, -0.02, 0.0), "rear": Vector3(0.04, 0.04, 0.0), "speed": 0.9},
	"alexander-volkanovski": {"idle": ["boxe_a", "boxe_c"], "lean": 4.0, "blade": 2.0, "lead": Vector3(0.10, -0.06, 0.0), "rear": Vector3(0.0, 0.04, -0.02), "speed": 1.22},
	"petr-yan": {"idle": ["boxe_c", "boxe_b"], "lean": 2.0, "blade": -8.0, "lead": Vector3(-0.06, 0.20, -0.06), "rear": Vector3(-0.06, 0.18, -0.06), "speed": 0.96},
	"cory-sandhagen": {"idle": ["solto_a", "solto_b"], "lean": -3.0, "blade": 6.0, "lead": Vector3(0.28, -0.40, 0.04), "rear": Vector3(0.12, -0.24, 0.04), "speed": 1.22},
	"robert-whittaker": {"idle": ["solto_a"], "lean": -1.0, "blade": 16.0, "lead": Vector3(0.38, -0.40, 0.0), "rear": Vector3(0.08, -0.24, 0.0), "speed": 1.25},
	"stephen-thompson": {"idle": ["solto_a"], "lean": -5.0, "blade": 26.0, "lead": Vector3(0.44, -0.86, 0.04), "rear": Vector3(0.14, -0.70, 0.0), "speed": 1.3},
	"valentina-shevchenko": {"idle": ["firme_b", "boxe_c"], "lean": -1.0, "blade": 8.0, "lead": Vector3(0.22, -0.12, 0.0), "rear": Vector3(0.04, -0.02, 0.0), "speed": 1.0},
	"weili-zhang": {"idle": ["boxe_c", "solto_b"], "lean": 2.0, "blade": 4.0, "lead": Vector3(0.12, -0.12, 0.0), "rear": Vector3(0.0, 0.0, 0.0), "speed": 1.25},
	"rose-namajunas": {"idle": ["solto_a", "solto_b"], "lean": 0.0, "blade": 10.0, "lead": Vector3(0.20, -0.34, 0.0), "rear": Vector3(0.05, -0.16, 0.0), "speed": 1.25},
	"carlos-prates": {"idle": ["firme_a", "firme_b"], "lean": -6.0, "blade": -2.0, "lead": Vector3(0.32, -0.30, 0.04), "rear": Vector3(0.10, -0.14, 0.04), "speed": 0.8},
	"diego-lopes": {"idle": ["boxe_b", "solto_b"], "lean": 1.0, "blade": -2.0, "lead": Vector3(0.14, -0.10, 0.02), "rear": Vector3(0.04, -0.02, 0.02), "speed": 1.05},
	"jiri-prochazka": {"idle": ["solto_a", "baixo_a"], "lean": 1.0, "blade": 6.0, "lead": Vector3(0.34, -0.92, 0.12), "rear": Vector3(0.22, -0.80, 0.14), "speed": 1.12},
	"magomed-ankalaev": {"idle": ["firme_a", "boxe_b"], "lean": 0.0, "blade": 4.0, "lead": Vector3(0.24, -0.06, 0.0), "rear": Vector3(0.02, 0.02, 0.0), "speed": 0.84},
	"alexandre-pantoja": {"idle": ["boxe_b", "solto_b"], "lean": 3.0, "blade": -4.0, "lead": Vector3(0.12, -0.10, 0.02), "rear": Vector3(0.04, -0.04, 0.02), "speed": 1.12},
	"michael-chandler": {"idle": ["boxe_c", "baixo_b"], "lean": 6.0, "blade": 0.0, "lead": Vector3(0.06, 0.02, -0.02), "rear": Vector3(0.0, 0.08, -0.04), "speed": 1.24},
	"kevin-holland": {"idle": ["solto_a", "firme_b"], "lean": -5.0, "blade": 14.0, "lead": Vector3(0.44, -0.58, 0.04), "rear": Vector3(0.12, -0.30, 0.02), "speed": 1.06},
	"derrick-lewis": {"idle": ["firme_a"], "lean": 1.0, "blade": -6.0, "lead": Vector3(0.22, -0.24, 0.02), "rear": Vector3(0.10, -0.12, 0.04), "speed": 0.72},
	"nate-diaz": {"idle": ["boxe_b", "firme_b"], "lean": -2.0, "blade": 12.0, "lead": Vector3(0.44, -0.08, 0.0), "rear": Vector3(0.10, 0.02, 0.0), "speed": 0.94},
	"khabib-nurmagomedov": {"idle": ["firme_a", "boxe_b"], "lean": 2.0, "blade": -4.0, "lead": Vector3(0.36, -0.14, 0.0), "rear": Vector3(0.12, -0.02, 0.02), "speed": 0.94},
	"shavkat-rakhmonov": {"idle": ["firme_a", "firme_b"], "lean": -2.0, "blade": 2.0, "lead": Vector3(0.24, -0.02, 0.0), "rear": Vector3(0.06, 0.04, 0.0), "speed": 0.84},
	"umar-nurmagomedov": {"idle": ["solto_a", "firme_b"], "lean": -2.0, "blade": 12.0, "lead": Vector3(0.36, -0.30, 0.02), "rear": Vector3(0.08, -0.10, 0.0), "speed": 1.12},
	"belal-muhammad": {"idle": ["boxe_c", "boxe_b"], "lean": 3.0, "blade": 0.0, "lead": Vector3(0.06, 0.08, -0.02), "rear": Vector3(0.0, 0.10, -0.03), "speed": 1.06},
	"paddy-pimblett": {"idle": ["firme_b", "solto_b"], "lean": -3.0, "blade": 4.0, "lead": Vector3(0.28, -0.30, 0.04), "rear": Vector3(0.10, -0.10, 0.06), "speed": 1.05},
}

## Base de cada escola: comprimento (um pé à frente do outro) e largura (para o lado), em pernas; até onde a perna mais
## esticada estica, no quadrado da fração do osso; e a altura da bacia, em pernas. Nas lutas medidas em vídeo o joelho dobra de
## 15 a 18 graus e os pés ficam a um quarto da altura do atleta (docs/COMPORTAMENTO_REAL.md): aqui a base comum dobra 25 e o
## wrestler, 42. O caratê fica comprido e de lado, o muay thai curto e alto, o wrestler aberto e baixo.
const BASES := {
	"mma": Vector4(0.55, 0.33, 0.953, 0.922),
	"boxe": Vector4(0.56, 0.31, 0.941, 0.916),
	"thai": Vector4(0.44, 0.34, 0.981, 0.950),
	"kick": Vector4(0.53, 0.32, 0.970, 0.935),
	"dutch": Vector4(0.53, 0.33, 0.949, 0.923),
	"kyokushin": Vector4(0.48, 0.36, 0.970, 0.938),
	"karate": Vector4(0.72, 0.26, 0.941, 0.892),
	"tkd": Vector4(0.64, 0.25, 0.970, 0.923),
	"capoeira": Vector4(0.66, 0.38, 0.910, 0.874),
	"wrestler": Vector4(0.58, 0.42, 0.872, 0.862),
	"greco": Vector4(0.50, 0.43, 0.905, 0.892),
	"judo": Vector4(0.50, 0.40, 0.957, 0.924),
	"sambo": Vector4(0.56, 0.38, 0.933, 0.905),
	"sumo": Vector4(0.50, 0.47, 0.835, 0.847),
	"bjj": Vector4(0.53, 0.35, 0.941, 0.917),
}

## Quanto dobra o joelho da perna mais esticada na guarda de cada escola, em graus, com o atleta no alto do balanço. A conta é
## a da tela (`_tallest`): da ponta da bacia ao tornozelo, com a profundidade.
const KNEES := {"mma": 16.0, "boxe": 17.0, "thai": 12.0, "kick": 14.0, "dutch": 17.0, "kyokushin": 15.0, "karate": 17.0, "tkd": 13.0,
	"capoeira": 30.0, "wrestler": 29.0, "greco": 24.0, "judo": 16.0, "sambo": 21.0, "sumo": 40.0, "bjj": 19.0}

static var _raw := PackedByteArray()
static var _from := 0
static var _wide := 73
static var _scale := 1.0 / 8192.0
static var _clips := {}

## Estado de cada lutador: última pose, resto da troca de trecho e peso.
var _out: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _rest: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _key := ["", ""]
var _scene := ["", ""]
var _phase := [0.0, 0.0]
var _face := [0.0, 0.0]
## Onde o quadril estaria sem a emenda, no último quadro.
var _seat := [Vector3.ZERO, Vector3.ZERO]
var _rush := [Vector3.ZERO, Vector3.ZERO]
var _step := [0.0, 0.0]
var _round := [0, 0]
var _w := [0.0, 0.0]
var _clock := [0.0, 0.0]
## Quanto cada mão (a da frente, a de trás) está no golpe gravado, e o resto do golpe anterior.
var _strike := [Vector2.ZERO, Vector2.ZERO]
var _left := [Vector2.ZERO, Vector2.ZERO]
## Onde estavam no último quadro a bacia, o pescoço, a cabeça e as duas mãos, e o que sobrou da
## posição delas quando o lance trocou. A sobra some em décimos de segundo.
var _shown: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _pace: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _gap: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _fresh := [false, false]
var _arm_phase := Vector2.ONE
## Quanto o meio dos pés está à frente do quadril, já amaciado: o quadril não dá um tranco a cada passo.
var _mid := [0.0, 0.0]
## Logo depois de um corte de cena a guarda gravada já entra inteira; no meio da luta ela sempre chega aos poucos.
var _cold := [true, true]
## Pernas gravadas: quem procura o passo, quanto elas mandam e o que mostraram neste quadro.
var _walk: Array[Footwork] = [Footwork.new(), Footwork.new()]
var _firm := [0.0, 0.0]
var _feet: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _turn := [0.0, 0.0]
var _side := [0.0, 0.0]
var _lead := ["", ""]
var _sway := [Vector3.ZERO, Vector3.ZERO]
## Bacia assentada: onde ela mora na guarda (devagar), onde a gravação a põe agora (depressa) e quanto do
## corpo está num golpe. Frente, cima e lugar sobre os pés.
var _home: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _near: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _busy := [0.0, 0.0]
## Quanto do balanço gravado da bacia fica na guarda: giro e tombo, lugar sobre os pés e sobe-e-desce. Quem foi
## gravado treinava boxe sozinho, quicando; quem luta MMA guarda a bacia e só a solta no golpe.
const SETTLE_TURN := 0.11
const SETTLE_SLIDE := 0.20
## Segundos que o quadril leva para seguir o pé que pisou.
const SETTLE_BRAKE := 0.30
const SETTLE_BOB := 0.52
## O peito e o prumo da guarda gravada ficam com esta parte do balanço; as mãos seguem inteiras.
const SETTLE_CHEST := 0.31
## Altura média da bacia em quem foi gravado, em pernas, e quanto do sobe e desce lento dele a guarda deste atleta aceita.
const SETTLE_MEAN := 0.890
const SETTLE_DRIFT := 0.014
## Bacia do boxeador no ringue, em pernas.
const SETTLE_LOW := 0.905
## O balanço de quem espera: ciclos por segundo, quanto a bacia cede (em pernas) e quanto o tronco sai da linha.
const RHYTHM := 1.30
const RHYTHM_DIP := 0.038
const RHYTHM_LEAN := 0.14
## Quanto a bacia recua para o peso ficar entre os dois pés, em pernas. A gravação de boxe pesa na perna da frente.
const CENTER := 0.050
## Calcanhar de trás fora da lona na guarda, em seno do ângulo do pé: quem está pronto para sair pisa na bola do pé.
const HEEL := 0.22
const SHARE := Vector3(-0.022, -0.05, 0.075)
const SHARE_RATE := 1.6
## Quanto o quadril volta para cima dos pés na guarda. Em quem foi gravado ele foge 7 por cento da perna para a frente e 5 para o lado.
const ON_FEET := 0.60
var _over := [Vector3.ZERO, Vector3.ZERO]
## Essa volta já aplicada, e os segundos que ela leva.
var _ride := [Vector3.ZERO, Vector3.ZERO]
const RIDE_BRAKE := 0.12
const LEVEL_RATE := 2.2
## Quanto a bacia pode passar do alcance da perna esticada, em pernas: o calcanhar sobe (`Steady3D.heels`) e a ponta do pé fica.
const HEEL_ROOM := 0.03
## Da ponta da bacia ao meio dela, em pernas.
const HALF_HIP := 0.13
## Escolas de pé mais assentado que o do boxeador na ponta do pé: quanto do calcanhar leve cada uma usa.
const FLAT := {"mma": 0.68, "thai": 0.45, "kick": 0.72, "dutch": 0.62, "kyokushin": 0.50, "wrestler": 0.68, "greco": 0.50, "judo": 0.40, "sambo": 0.60, "sumo": 0.10, "bjj": 0.50}
## No soco o calcanhar do lado que bate sobe até aqui (seno) e a bacia gira estes graus a mais, antes do ombro.
const DRIVE_HEEL := 0.55
## Até onde o calcanhar sobe no meio de um passo da guarda, em graus do pé com a lona.
const STEP_HEEL := 30.0
const DRIVE_HIP := 13.0
var _pulse := [0.0, 0.0]
var _give := [0.0, 0.0]
## Quanto a guarda está solta: 0 toda armada, 1 longe do outro (`RELAX`).
var _slack := [0.0, 0.0]
## Quanto a bacia saiu do lugar gravado para os dois joelhos dividirem o peso (`_share`).
var _even := [Vector3.ZERO, Vector3.ZERO]
var _aloft := [[false, false], [false, false]]
## A altura da bacia na guarda, em pernas (`_level_of`), negativa enquanto ninguém a mediu.
var _level_at := [-1.0, -1.0]
## Peso que já passou de um pé para o outro (-1 a 1).
var _load := [0.0, 0.0]
## Lugar do quadril sobre os pés no quadro anterior, já freado.
var _berth: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _lean: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
## Altura do quadril na guarda no quadro anterior (em U; negativa quando ainda não há), a duração do quadro e quanto ela
## ficou acima ou abaixo da conta da base neste quadro.
var _tall: Array[Array] = [[-1.0, 0.0, 0.0, 0.0], [-1.0, 0.0, 0.0, 0.0]]
## Até onde a perna mais esticada da guarda estica: o quadrado da fração do osso (0,962 deixa o joelho com uns 22 graus).
const STAND := 0.921
## Quanto a guarda sobe por ter os calcanhares leves e o encaixe da coxa abaixo do meio da bacia, em pernas.
const ON_TOES := 0.045
const UNLOCKED := 0.983 ## Joelho de 15 graus: ninguém fica na guarda com a perna travada.
## Até onde essa perna pode esticar enquanto o quadril ainda não acompanhou a passada, e a pressa dele: fração da
## diferença que cobra por segundo e o máximo, em U por segundo.
const STRIDE := 0.975
const SETTLE_LEG := [3.0, 12.0] ## Parado na guarda e andando: quem anda de verdade não pode ficar agachado à espera.
const SETTLE_PACE := Vector2(0.25, 0.75) ## Em pernas por segundo.
const SETTLE_LEG_MAX := 3.2
## Balançado (`reel`, de 0 a 1): quanto o tronco pende e oscila, a cabeça cai, as mãos descem e a bacia afunda.
const REEL_BOW := 11.0 ## graus para a frente
const REEL_ROLL := 9.0 ## graus para cada lado
const REEL_NOD := 16.0 ## graus do queixo para o peito
const REEL_SINK := 0.060 ## pernas
const REEL_DRIFT := 0.055 ## pernas, para cada lado
const REEL_HANDS := 0.55 ## quanto o antebraço da guarda desce
## Fintas, mão que mede e troca de nível entre os golpes, e o gesto deste quadro.
var play := GuardPlay.new()
## Quanto da curva da guarda (`HUNCH`) cada um tem agora. A pose já sai com ela, então a reprise a repete.
var _hunch := [0.0, 0.0]
var _gesture := [[0, 0.0, 0.0, 0.0], [0, 0.0, 0.0, 0.0]]
var _reel := [0.0, 0.0]
var _reel_t := [0.0, 0.0]
## A pancada que acabou de entrar: as mãos descem por um instante, sem o tronco ir junto (ele está indo
## para trás com o golpe). O joelho que cede nessa hora vem do `crouch` da reação (`HitReaction`).
var _dip := [0.0, 0.0]
var _trunk_home: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _trunk_near: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]


static func ready() -> bool:
	if not _clips.is_empty():
		return true
	if not FileAccess.file_exists(PATH):
		return false
	var data := FileAccess.get_file_as_bytes(PATH).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if data.size() < 8 or data.slice(0, 4).get_string_from_ascii() != "NLM1":
		return false
	var size := data.decode_u32(4)
	var info: Dictionary = JSON.parse_string(data.slice(8, 8 + size).get_string_from_utf8())
	_from = 8 + size
	_from += (4 - _from % 4) % 4
	_wide = int(info.campos)
	_scale = 1.0 / float(info.escala)
	_raw = data
	_clips = info.clipes
	return true


static func clip(name: String, pick := 0) -> Dictionary:
	if not ready() or not _clips.has(name):
		return {}
	var list: Array = _clips[name]
	return list[posmod(pick, list.size())]


## Lê `count` campos no quadro `t` (com fração). O ciclo dá a volta; o golpe para na ponta.
static func read(c: Dictionary, t: float, loop: bool, count := UPPER) -> PackedVector3Array:
	var n := int(c.n)
	var a := 0
	var b := 0
	var k := 0.0
	if loop:
		t = fposmod(t, float(n))
		a = mini(int(t), n - 1)
		b = (a + 1) % n
		k = t - a
	else:
		t = clampf(t, 0.0, float(n - 1))
		a = int(t)
		b = mini(a + 1, n - 1)
		k = t - a
	var pa := _from + (int(c.at) + a) * _wide * 2
	var pb := _from + (int(c.at) + b) * _wide * 2
	var out := PackedVector3Array()
	out.resize(count)
	for i in count:
		var o: int = AT[i] * 2
		var va := Vector3(_raw.decode_s16(pa + o), _raw.decode_s16(pa + o + 2), _raw.decode_s16(pa + o + 4))
		var vb := Vector3(_raw.decode_s16(pb + o), _raw.decode_s16(pb + o + 2), _raw.decode_s16(pb + o + 4))
		out[i] = va.lerp(vb, k) * _scale
	return out


## Três números seguidos do quadro `t`, para trechos que guardam ali outra coisa.
static func field(c: Dictionary, t: float, from: int) -> Vector3:
	t = clampf(t, 0.0, float(int(c.n) - 1))
	var at := _from + (int(c.at) + int(t)) * _wide * 2 + from * 2
	var next := at + (_wide * 2 if int(t) + 1 < int(c.n) else 0)
	var a := Vector3(_raw.decode_s16(at), _raw.decode_s16(at + 2), _raw.decode_s16(at + 4))
	var b := Vector3(_raw.decode_s16(next), _raw.decode_s16(next + 2), _raw.decode_s16(next + 4))
	return a.lerp(b, t - floorf(t)) * _scale


static func advance(c: Dictionary, t: float) -> float:
	var n := int(c.n)
	t = fposmod(t, float(n))
	var a := mini(int(t), n - 1)
	var here := float(_raw.decode_s16(_from + (int(c.at) + a) * _wide * 2 + (_wide - 1) * 2)) * _scale
	# Entre dois quadros a bacia avança junto com o resto do corpo; o último emenda na passada seguinte.
	var b := (a + 1) % n
	var next := float(_raw.decode_s16(_from + (int(c.at) + b) * _wide * 2 + (_wide - 1) * 2)) * _scale
	if b == 0:
		next += float(c.get("stride", 0.0))
	return lerpf(here, next, t - a)


static func mix(a: PackedVector3Array, b: PackedVector3Array, w: float) -> PackedVector3Array:
	if w <= 0.0005:
		return a
	if w >= 0.9995:
		return b
	var out := PackedVector3Array()
	out.resize(a.size())
	out[0] = a[0].lerp(b[0], w)
	for i in range(1, a.size()):
		out[i] = _toward(a[i], b[i], w)
	return out


static func _toward(a: Vector3, b: Vector3, w: float) -> Vector3:
	var v := a.lerp(b, w)
	var l := v.length()
	return v / l if l > 0.05 else b


## Trecho gravado de cada golpe da luta. Vazio: o golpe continua só com o desenho próprio.
static func strike_of(k: String, code: String, zone: String) -> String:
	if not code.ends_with("a"):
		return ""
	var body := zone == "body" or k.contains("corpo") or k.contains("costela") or k.contains("plexo") or k.contains("figado") or k.contains("cintura")
	if k == "backfist" or k == "soco_giratorio" or k.begins_with("palmada"):
		return ""
	var front := code.begins_with("L")
	if k.begins_with("uppercut") or k == "jab_ascendente":
		if body and front:
			return "gancho_corpo"
		return "uppercut" if front else "uppercut_tras"
	if k.begins_with("gancho") or k.begins_with("cruzado") or k == "soco_cintura":
		if body:
			return "gancho_corpo" if front else "gancho_corpo_tras"
		return "gancho" if front else "gancho_tras"
	if k.begins_with("overhand"):
		return "gancho" if front else "overhand"
	if front:
		if body:
			return "jab_corpo"
		return "jab_longo" if k in ["jab_passo", "jab_encontro", "jab_angulo", "direto_troca"] else "jab"
	return "direto_corpo" if body else "direto"


## Chutes que têm desenho próprio: giros, truques, pisadas e o que sai de um salto.
const OWN_KICKS := ["chute_chicote", "chute_alto_chicote", "chute_machado", "chute_crescente", "chute_gancho", "chute_pergunta",
	"chute_pergunta_frente", "chute_voador", "chute_frontal_salto", "chute_giratorio", "chute_rodado", "chute_meia_lua",
	"chute_obliquo", "chute_joelho_falso", "chute_pontape", "chute_lateral_perna"]


## Trecho gravado de cada chute. Vazio: o chute continua só com o desenho.
static func kick_of(k: String, code: String) -> String:
	if not code.ends_with("l") or not k.begins_with("chute_") or k in OWN_KICKS:
		return ""
	if k.begins_with("chute_frontal") or k == "chute_escora":
		return "frontal"
	return "lateral" if k.begins_with("chute_lateral") else "circular"


## No chute circular do karatê gravado a bacia ainda está a 60° quando a canela chega, e o tronco só cai para trás
## depois. No de MMA o quadril passa por cima junto com o impacto: aqui vão os graus que faltam no contato.
## x: giro a mais da bacia; y: queda a mais do tronco para longe do alvo.
const OVER := {"head": Vector2(26.0, 24.0), "body": Vector2(22.0, 20.0), "legs": Vector2(16.0, 9.0), "leg": Vector2(16.0, 9.0)}


## O chute gravado neste instante, já virado para o lado do atleta. Sai só do lance: a reprise refaz a mesma conta.
static func kick(i: int, r: Rig2D, cue: Dictionary, turn: float) -> Dictionary:
	if String(cue.get("type", "")) != "golpe" or int(cue.get("side", -1)) != i or String(cue.get("pos", "")) != "solto" or r.boxing:
		return {}
	var c := clip(kick_of(String(cue.k), String(cue.code)), _seed(i, cue))
	if c.is_empty():
		return {}
	var p := clampf(float(cue.p), 0.0, 1.0)
	var at := clampf(float(cue.at), 0.05, 0.95)
	var seconds := clampf(float(cue.get("seconds", 0.6)), 0.3, 1.6)
	var past := (p - at) * seconds
	# Chute na perna não recolhe o joelho lá em cima: bate e já desce.
	var out := Vector2(0.06, 0.26) if String(cue.zone) in ["leg", "legs"] else Vector2(0.17, 0.38)
	# O pé está de volta na lona antes de o lance acabar, ou antes do próximo golpe já engatilhado.
	var room := maxf(0.10, ((0.74 if bool(cue.get("linked", false)) else 0.97) - at) * seconds)
	out = Vector2(minf(out.x, room * 0.36), minf(out.y, room))
	var left := 1.0 - smoothstep(out.x, out.y, past)
	var w := smoothstep(0.03, at * 0.55, p) * left
	if w <= 0.001:
		return {}
	# A perna gravada leva 21 quadros da lona ao alvo. O lance mais curto acelera a armação.
	var step := past * 60.0
	if step < 0.0:
		step *= maxf(1.0, 21.0 / maxf(4.0, at * seconds * 54.0))
	var now := read(c, float(c.hit) + step, false, 20)
	var end := read(c, float(c.hit), false, 20)
	if r.video_motion and not AppSettings.reduce_motion and VideoMotion.enabled():
		now = VideoMotion.spatial(now, kick_of(String(cue.k), String(cue.code)), p, at)
	var lead := String(cue.code).begins_with("L")
	var south := (r.lead() == "n") == (r.dir > 0.0)
	var flip := south != lead
	var upper := now.slice(0, UPPER)
	if lead:
		for n in UPPER:
			upper[n].z *= -1.0
		for n in 2:
			var arm := upper[R_UP + n]
			upper[R_UP + n] = upper[L_UP + n]
			upper[L_UP + n] = arm
	var side := func(v: Vector3) -> Vector3: return world(v, r.dir, flip, turn)
	var ball := now[L_ANKLE] + now[L_FOOT] * 0.15
	var over := smoothstep(at * 0.42, at * 0.94, p) * (1.0 - smoothstep(0.02, 0.20, past)) * left
	return {"w": w, "over": over, "seat": smoothstep(0.0, at * 0.85, p) * left, "leg": (r.lead() if lead else r.rear()) + "l", "brace": (r.rear() if lead else r.lead()) + "l", "lead": lead, "zone": String(cue.zone),
		"straight": kick_of(String(cue.k), String(cue.code)) != "circular", "upper": upper,
		"thigh": side.call(now[R_THIGH]), "shin": side.call(now[R_SHIN]), "foot": side.call(now[R_FOOT]),
		"brace_thigh": side.call(now[L_THIGH]), "sole": side.call(now[L_FOOT]),
		"reach": side.call(end[R_THIGH] * r.thigh_length + end[R_SHIN] * r.shin_length),
		"rise": clampf((now[R_THIGH].y + 0.95) / maxf(0.2, end[R_THIGH].y + 0.95), 0.0, 1.0),
		"hip": side.call(Vector3(now[HIP].x - ball.x, now[HIP].y - ball.y - SOCKET, now[HIP].z - ball.z))}


## O tronco do chute gravado por cima da guarda. Chute baixo pede menos queda para trás que chute alto.
static func _lean_back(pose: PackedVector3Array, kick: Dictionary) -> PackedVector3Array:
	var w := float(kick.w)
	var upper: PackedVector3Array = kick.upper
	var fall: float = {"leg": 0.45, "legs": 0.45, "head": 1.0}.get(String(kick.zone), 0.80)
	var out := pose.duplicate()
	for n: int in [HIP_F, CHEST_F, HEAD_F]:
		out[n] = _toward(pose[n], upper[n], w)
	for n: int in [HIP_U, CHEST_U, HEAD_U, NECK]:
		out[n] = _toward(pose[n], upper[n], w * fall)
	# O braço do lado que chuta desce para dar o balanço; o outro continua cuidando do queixo.
	for n in 2:
		out[R_UP + n] = _toward(pose[R_UP + n], upper[R_UP + n], w * (0.12 if kick.lead else 0.85))
		out[L_UP + n] = _toward(pose[L_UP + n], upper[L_UP + n], w * (0.85 if kick.lead else 0.12))
	if not kick.straight and float(kick.over) > 0.0:
		var gain: Vector2 = OVER.get(String(kick.zone), OVER.body) * float(kick.over)
		var around := deg_to_rad(gain.x) * (-1.0 if kick.lead else 1.0)
		var back := Basis(Vector3(0, 0, 1), deg_to_rad(gain.y))
		var half := Basis(Vector3(0, 0, 1), deg_to_rad(gain.y * 0.5))
		# A bacia lidera, o peito vem atrás e a cabeça continua olhando para o alvo.
		for n: int in [HIP_F, HIP_U]:
			out[n] = half * (Basis(Vector3.UP, around) * out[n])
		for n: int in [CHEST_F, CHEST_U]:
			out[n] = back * (Basis(Vector3.UP, around * 0.55) * out[n])
		out[NECK] = back * out[NECK]
		out[HEAD_U] = half * out[HEAD_U]
	return out


## O que a gravação da luta guarda deste instante, para a reprise repetir a mesma pose: a captura
## (peso, mãos, ossos e a sobra da emenda) e o tranco do golpe na cabeça, no tronco e na linha.
func tape(i: int, inertia: HitInertia) -> Array:
	var pose := [] if _out[i].is_empty() else [float(_w[i]), _strike[i], _out[i].duplicate(), _gap[i].duplicate(), float(_mid[i]), float(_firm[i]), _feet[i].duplicate(), float(_turn[i]), float(_give[i]), float(_slack[i]), float(_tall[i][2])]
	return [pose, inertia.head[i], inertia.trunk[i], float(inertia.drift[i])]


## Entre dois quadros gravados, na câmera lenta.
static func between(a: Array, b: Array, f: float) -> Array:
	var pose: Array = a[0]
	var next: Array = b[0]
	if not pose.is_empty() and not next.is_empty():
		var feet: PackedVector3Array = pose[6]
		var there: PackedVector3Array = next[6]
		if feet.size() == there.size():
			feet = feet.duplicate()
			for n in feet.size():
				feet[n] = feet[n].lerp(there[n], f)
		elif feet.is_empty() or (f > 0.5 and not there.is_empty()):
			# Um dos quadros pode vir sem os pés gravados (nocaute, chute). Valem os do outro enquanto `firm` sobe ou some.
			feet = there
		# O resíduo da passagem entre duas poses muda a cada amostra.
		# Um degrau no meio do intervalo fica evidente em câmera lenta.
		var gap: PackedVector3Array = pose[3]
		var after: PackedVector3Array = next[3]
		if gap.size() == 5 or after.size() == 5:
			var blend := PackedVector3Array()
			blend.resize(5)
			for n in 5:
				var before := gap[n] if gap.size() == 5 else Vector3.ZERO
				blend[n] = before.lerp(after[n] if after.size() == 5 else Vector3.ZERO, f)
			gap = blend
		pose = [lerpf(pose[0], next[0], f), (pose[1] as Vector2).lerp(next[1], f), mix(pose[2], next[2], f), gap, lerpf(pose[4], next[4], f),
			lerpf(pose[5], next[5], f), feet, lerpf(pose[7], next[7], f), lerpf(_given(pose), _given(next), f), lerpf(_loosened(pose), _loosened(next), f), lerpf(_risen(pose), _risen(next), f)]
	var loose: PackedVector3Array = a[4] if a.size() > 4 else PackedVector3Array()
	var later: PackedVector3Array = b[4] if b.size() > 4 else PackedVector3Array()
	if loose.size() == later.size():
		loose = loose.duplicate()
		for n in loose.size():
			loose[n] = loose[n].lerp(later[n], f)
	elif f > 0.5:
		loose = later
	var swing: PackedVector3Array = a[5] if a.size() > 5 else PackedVector3Array()
	var after: PackedVector3Array = b[5] if b.size() > 5 else PackedVector3Array()
	if swing.size() == after.size():
		swing = swing.duplicate()
		for n in swing.size():
			swing[n] = swing[n].lerp(after[n], f)
	elif f > 0.5:
		swing = after
	var out := [pose, (a[1] as Vector3).lerp(b[1], f), (a[2] as Vector3).lerp(b[2], f), lerpf(a[3], b[3], f), loose, swing, slumped(a).lerp(slumped(b), f)]
	if a.size() > 7 and b.size() > 7:
		out.append(_parted(a[7], b[7], f))
		if a.size() > 8 and b.size() > 8:
			out.append(Steady.between(a[8], b[8], f))
			if a.size() > 9 and b.size() > 9:
				# Onde o outro mirou: o quanto a pancada anterior tinha levado o corpo.
				out.append(_parted(a[9], b[9], f))
				if a.size() > 10 and b.size() > 10:
					# Quanto a pose da transmissão estava na guarda enquanto o soco era do corpo inteiro.
					out.append(lerpf(a[10], b[10], f))
	return out


## A separação dos corpos (`apart_3d.gd`) entre dois quadros. Quadro sem correção vale zero.
static func _parted(a: PackedVector3Array, b: PackedVector3Array, f: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for n in maxi(a.size(), b.size()):
		out.append((a[n] if n < a.size() else Vector3.ZERO).lerp(b[n] if n < b.size() else Vector3.ZERO, f))
	return out


## A mesma gravação vista do outro lado do octógono: o que pende para um lado gira com a câmera.
static func turned(take: Array) -> Array:
	var pose: Array = take[0]
	if not pose.is_empty() and (pose[3] as PackedVector3Array).size() == 5:
		var gap := PackedVector3Array()
		for n: int in [0, 1, 2, 4, 3]:
			gap.append((pose[3] as PackedVector3Array)[n] * Vector3(-1, 1, -1))
		pose = [pose[0], pose[1], pose[2], gap, pose[4], pose[5], pose[6], pose[7], _given(pose), _loosened(pose)]
	if not pose.is_empty() and not (pose[6] as PackedVector3Array).is_empty():
		# A pose é a mesma lista guardada no quadro da reprise: virar os pés nela mesma virava de novo a cada vez que o
		# quadro voltava à tela, e na câmera lenta as pernas alternavam de lado.
		pose = pose.duplicate()
		var feet: PackedVector3Array = (pose[6] as PackedVector3Array).duplicate()
		for n in range(1, feet.size()):
			feet[n] *= Vector3(-1, 1, -1)
		pose[6] = feet
	var loose: PackedVector3Array = (take[4] as PackedVector3Array).duplicate() if take.size() > 4 else PackedVector3Array()
	for n in loose.size():
		# Depois dos pontos vêm o giro da cabeça, que não é direção, e na luta de chão as mãos abertas.
		if n != BODY and n != BODY + 4:
			loose[n] *= Vector3(-1, 1, -1)
	var swing: PackedVector3Array = (take[5] as PackedVector3Array).duplicate() if take.size() > 5 else PackedVector3Array()
	for n in swing.size():
		swing[n] *= Vector3(-1, 1, -1)
	var out := [pose, (take[1] as Vector3) * Vector3(1, -1, 1), (take[2] as Vector3) * Vector3(1, -1, 1), -float(take[3]), loose, swing, slumped(take)]
	if take.size() > 7:
		out.append(PackedVector3Array(Array(take[7]).map(func(v: Vector3) -> Vector3: return v * Vector3(-1, 1, -1))))
		if take.size() > 8:
			out.append(Steady.turned(take[8]))
			if take.size() > 9:
				out.append(PackedVector3Array(Array(take[9]).map(func(v: Vector3) -> Vector3: return v * Vector3(-1, 1, -1))))
				if take.size() > 10:
					out.append(take[10])
	return out


## Quanto o corpo cedia ao golpe (`HitInertia.slump`). As fitas de antes da 4.23 não trazem o campo.
static func slumped(take: Array) -> Vector3:
	return take[6] if take.size() > 6 else Vector3.ZERO


## Quanto o joelho cedia no quadro gravado. As fitas de antes da 4.19 não trazem o campo.
static func _given(pose: Array) -> float:
	return float(pose[8]) if pose.size() > 8 else 0.0


## Quanto a guarda estava solta no quadro gravado. Antes da 4.22 ela ficava sempre armada.
static func _loosened(pose: Array) -> float:
	return float(pose[9]) if pose.size() > 9 else 0.0


## Quanto a altura do quadril gravada fugia da conta da base (`_eased`).
static func _risen(pose: Array) -> float:
	return float(pose[10]) if pose.size() > 10 else 0.0


## A pose da reprise: a que foi ao ar, sem refazer a conta.
func played(i: int, r: Rig2D, j: Dictionary, cue: Dictionary, take: Array) -> Dictionary:
	_w[i] = float(take[0])
	_out[i] = take[2]
	_gap[i] = take[3]
	_mid[i] = take[4]
	_firm[i] = take[5]
	_feet[i] = take[6]
	_turn[i] = take[7]
	_give[i] = _given(take)
	_slack[i] = _loosened(take)
	_fresh[i] = false
	_step[i] = 0.0
	_plant(r, j, _feet[i], float(_firm[i]))
	var hit: bool = String(cue.get("type", "")) == "golpe" and int(cue.get("side", -1)) == i
	var name := strike_of(String(cue.k), String(cue.code), String(cue.zone)) if hit else ""
	var out := _sheet(i, r, take[1], name, cue, _style_of(r))
	out["rise"] = _risen(take)
	return out


static func _style_of(r: Rig2D) -> Dictionary:
	if not r.capture_style.is_empty():
		return r.capture_style
	return OWN.get(String(r.face.get("real_key", "")), STYLES.get(r.family(), STYLES.mma))


## A base deste atleta: a da escola, com um pouco dele mesmo. Quem tem perna longa para a altura pisa mais aberto e quem
## cansa deixa a base encurtar.
static func base_of(r: Rig2D) -> Vector4:
	var out: Vector4 = BASES.get(r.family(), BASES.mma)
	var own := sin(float(r.manner.phase) * 7.3)
	out.x *= 1.0 + 0.05 * own - 0.06 * float(r.winded)
	out.y *= 1.0 + 0.06 * sin(float(r.manner.phase) * 11.9)
	out.z += 0.006 * own
	# A base que o jogador desenhou na Oficina.
	var tall := float(r.capture_style.get("height", 1.0))
	out *= Vector4(float(r.capture_style.get("length", 1.0)), float(r.capture_style.get("width", 1.0)), tall, tall)
	# Com os pés mais abertos a bacia desce: a perna nunca trava reta.
	out.z = minf(out.z, UNLOCKED)
	out.w = minf(out.w, sqrt(maxf(0.3, UNLOCKED - 0.25 * (out.x * out.x + out.y * out.y)))) + ON_TOES
	return out


func _sheet(i: int, r: Rig2D, hands: Vector2, name: String, cue: Dictionary, style: Dictionary) -> Dictionary:
	var shot := kick(i, r, cue, float(_turn[i]))
	var filmed := String(cue.get("type", "")) == "golpe" and int(cue.get("side", -1)) == i and kick_of(String(cue.k), String(cue.code)) != ""
	return {"w": float(_w[i]), "filmed": filmed, "strike": maxf(maxf(hands.x, hands.y), float(shot.get("w", 0.0))), "hands": hands, "kick": shot, "arm": ("L" if String(cue.get("code", "")).begins_with("L") else "R") if name != "" else "",
		"low": name != "" and cue.zone != "head", "pose": _out[i], "hit": _ends(i, name, cue), "style": style, "mean": _mean(String((style.idle as Array)[0])), "mid": float(_mid[i]),
		"firm": float(_firm[i]), "feet": _feet[i], "turn": float(_turn[i]), "give": float(_give[i]), "slack": float(_slack[i]), "tall": _tall[i],
		"struck": 1.0 if String(cue.get("type", "")) == "golpe" and int(cue.get("side", -1)) != i and bool(cue.get("hit", false)) and float(cue.get("p", 0.0)) >= float(cue.get("at", 0.4)) else 0.0}


## Emenda de dois lances: no quadro da troca o corpo continua de onde estava e só depois cede.
func join(i: int, part: int, to: Vector3, u: float, touch := 0.0) -> Vector3:
	if part == 0:
		# O quadril do desenho às vezes sobe ou desce de um quadro para o outro. Gente não: acima da
		# velocidade de quem luta, o corpo inteiro parte de onde estava. Só vale para o salto: a arrancada
		# que já vinha rápida segue o caminho dela.
		if _shown[i].size() == 5 and float(_step[i]) > 0.0:
			var hop := (to - (_seat[i] as Vector3)) / (u * float(_step[i]))
			var kick := hop - (_rush[i] as Vector3)
			_rush[i] = hop
			if minf(absf(hop.y), absf(kick.y)) > 8.5 or minf(Vector2(hop.x, hop.z).length(), Vector2(kick.x, kick.z).length()) > 13.0:
				_fresh[i] = true
		_seat[i] = to
	if _fresh[i] and _shown[i].size() == 5:
		if _gap[i].size() != 5:
			_gap[i].resize(5)
		var off := _shown[i][part] - to
		if _pace[i].size() == 5:
			# Continua com a velocidade que tinha, em vez de parar um quadro e sair correndo.
			# Na troca de golpe há também a correção de cotovelo e guarda.
			# Aplicar o limite por segundo de luta, inclusive em câmera lenta.
			var dt := minf(0.025, float(_step[i]))
			off += _pace[i][part].limit_length((2.9 if part > 2 else 4.3) * dt * u)
		_gap[i][part] = off if off.length() < 1.6 * u else Vector3.ZERO
	elif part >= 3 and _arm_phase[i] < 1.0 and _step[i] > 0.0 and _shown[i].size() == 5:
		# Na passagem de uma guarda baixa à preparação do ataque, o
		# cotovelo começa a conduzir. Levar parte do embalo da mão
		# anterior e liberar a trajetória antes da extensão e do contato.
		var dt := float(_step[i])
		var phase := _arm_phase[i]
		var before := _shown[i][part]
		var aim := to + _gap[i][part] if _gap[i].size() == 5 else to
		var drift := _pace[i][part].limit_length(4.8*dt*u)
		var next := before + drift
		var limit := lerpf(9.4,32.0,smoothstep(0.0,0.78,phase))*dt*u
		var offset := next.move_toward(aim,limit)-aim
		if offset.length_squared() > 0.000001:
			if _gap[i].size() != 5:
				_gap[i].resize(5)
			_gap[i][part] += offset.limit_length(0.77*u)*(1.0-smoothstep(0.39,1.0,phase))
	# `touch`: no instante do contato a mão precisa estar no alvo, então o que sobrou da emenda sai do caminho.
	return to + _gap[i][part] * (1.0 - touch) if _gap[i].size() == 5 else to


## Quanto tempo de luta este quadro andou.
func lapse(i: int) -> float:
	return float(_step[i])


## O lance deste lutador trocou neste quadro?
func swapped(i: int) -> bool:
	return _fresh[i] and _shown[i].size() == 5


func keep(i: int, part: int, at: Vector3) -> void:
	if _shown[i].size() != 5:
		_shown[i].resize(5)
	if _pace[i].size() != 5:
		_pace[i].resize(5)
	var before := _shown[i][part]
	_pace[i][part] = at - before if before != Vector3.ZERO else Vector3.ZERO
	_shown[i][part] = at


## Direção do braço e do antebraço no instante em que a gravação toca o alvo.
func _ends(i: int, name: String, cue: Dictionary) -> Array:
	if name == "":
		return []
	var c := _take(i, name, cue)
	var pose := read(c, float(c.hit), false)
	return [pose[L_UP], pose[L_FORE]] if String(cue.code).begins_with("L") else [pose[R_UP], pose[R_FORE]]


## A mesma gravação do começo ao fim do golpe, sorteada pelo próprio lance.
static func _take(i: int, name: String, cue: Dictionary) -> Dictionary:
	return clip(name, _seed(i, cue))


static func _seed(i: int, cue: Dictionary) -> int:
	return hash([String(cue.k), roundi(clampf(float(cue.get("seconds", 0.42)), 0.2, 1.2) * 1000.0), i])


## As pernas deste quadro, casadas com o caminho que a luta pede, e a bacia que vem com elas.
## A lona andou embaixo deles: o pé preso vai com ela.
func follow_mat(from: Vector2, to: Vector2) -> void:
	for walk in _walk:
		walk.follow_mat(from, to)


func _stand(i: int, r: Rig2D, j: Dictionary, pose: PackedVector3Array, blow: Dictionary, goal: float, dt: float, turn: float, style: Dictionary, back := -1.0) -> void:
	_turn[i] = turn
	var walk := _walk[i]
	if float(_side[i]) != r.dir:
		# Virou de costas: os pés que valiam eram os do outro lado.
		_side[i] = r.dir
		walk.reset()
		_firm[i] = 0.0
	# Na troca de base a perna que era da frente passa a ser a de
	# trás, mas o pé de apoio mantém a posição até o passo seguinte.
	if walk.live() and _lead[i] != r.lead():
		walk.adopt(walk.toes[1], walk.toes[0], 0.45 * float(j.U))
	_lead[i] = r.lead()
	var free := maxf(float(r._free_w.nl), float(r._free_w.fl))
	if back < 0.0:
		goal *= 1.0 - smoothstep(0.02, 0.5, free)
	else:
		goal = maxf(goal, 0.0 if goal <= 0.0 else back) * back
	goal *= 1.0 - smoothstep(0.45, 0.90, float(r.pose.get("crouch", 0.0)) - float(r.stance().get("crouch", 0.0)))
	# Quem vai chutar solta a base aos poucos: o pé de apoio vai da base larga para a do golpe sem escorregar na lona.
	# Depois de o peso sair dela, o resto some depressa.
	var let_go := 14.0 if back != 0.0 else (8.0 if float(_firm[i]) > 0.35 else 20.0)
	_firm[i] = goal if _cold[i] else lerpf(float(_firm[i]), goal, 1.0 - exp(-dt * (let_go if goal < float(_firm[i]) or back > 0.0 else 7.0)))
	if not Footwork.ready() or (goal <= 0.0 and float(_firm[i]) < 0.01):
		walk.reset()
		_firm[i] = 0.0
		_feet[i] = PackedVector3Array()
		return
	var u := float(j.U)
	var legs := (r.thigh_length + r.shin_length) * u
	var south := (r.lead() == "n") == (r.dir > 0.0)
	var spin := Basis(Vector3.UP, turn) * Basis(world(Vector3.RIGHT, r.dir, south), Vector3.UP, world(Vector3.BACK, r.dir, south))
	var sides := [r.rear() + "l", r.lead() + "l"]
	var drawn := []
	for sd: String in sides:
		drawn.append(Vector3((j[sd + "_toe"] as Vector2).x, maxf(0.0, float(j.gy) - (j[sd + "_toe"] as Vector2).y), float(r.feet_depth[sd]) + float(r.pose.get("zz", 0.0)) + (0.12 if sd == "nl" else -0.12) * u))
	if not walk.live():
		walk.adopt(drawn[0], drawn[1], 0.45 * u)
	# Quando o desenho retoma as pernas (chute, clinch), já no quadro em que uma delas sai, a ponta do pé já é a dele: só o calcanhar e o joelho cedem.
	var leaving: bool = goal < 0.05 or (back < 0.0 and (bool(r.free.nl) or bool(r.free.fl)))
	# A pancada levou o corpo: a passada procura o chão debaixo dele, e com pressa.
	var root := Vector3((j.hip as Vector2).x, 0.0, float(r.pose.get("orbit", 0.0)) + float(r.pose.get("zz", 0.0))) + sway[i] * u
	walk.urge = urge[i]
	var base := base_of(r)
	if not r.boxing:
		walk.settle_base(base.x, base.y)
	var got := walk.step(root, spin, legs, dt, float(style.speed), blow)
	if got.is_empty():
		_firm[i] = 0.0
		_feet[i] = PackedVector3Array()
		return
	var feet := PackedVector3Array([got.hip])
	if leaving:
		# A captura cede antes de o pé que vai chutar aliviar a carga.
		# Na emenda, conservar a última marca do antepé no plano da lona.
		# O calcanhar ainda pode girar. A perna livre sai sem restrição.
		if back == 0.0 and _feet[i].size() == 7:
			for n in 2:
				var sd: String = sides[n]
				var load := smoothstep(0.35,0.62,float(_firm[i])) * (1.0-smoothstep(0.0,0.12,float(r._free_w[sd])))
				var previous: Vector3 = _feet[i][2+3*n]
				var point: Vector3 = drawn[n]
				var high := maxf(previous.y,point.y)/u
				load *= 1.0-smoothstep(0.018,0.11,high)
				drawn[n] = point + (previous-point).slide(Vector3.UP).limit_length(0.16*u)*load
		walk.adopt(drawn[0], drawn[1], 0.45 * u)
	for n in 2:
		var toe: Vector3 = drawn[n] if leaving else got.toes[n]
		var sole := (got.heels[n] as Vector3).normalized()
		if n == 0 and not r.boxing and not leaving and blow.is_empty() and back < 0.0:
			sole = _on_the_ball(i, r, sole, float(style.speed))
		elif not r.boxing and not leaving and float(blow.get("drive", 0.0)) > 0.0 and n == int(blow.pivot):
			# O soco nasce do chão: o pé do lado que bate gira na bola, com o calcanhar para fora, e solta o quadril.
			var k := float(blow.drive)
			var heel := (spin * Vector3(-0.90, 0.0, 0.0)).normalized() * sqrt(1.0 - DRIVE_HEEL * DRIVE_HEEL) + Vector3.UP * DRIVE_HEEL
			if sole.y < heel.y:
				sole = _toward(sole, heel, 0.75 * k)
		if not leaving and float(walk.lift[n]) > 0.01:
			# No passo o calcanhar sai da lona antes da ponta do pé e pousa depois dela.
			var flat := Vector3(sole.x, 0.0, sole.z)
			if flat.length_squared() > 0.0001:
				var pitch := deg_to_rad(STEP_HEEL) * float(walk.lift[n])
				var raised := flat.normalized() * cos(pitch) + Vector3.UP * sin(pitch)
				if sole.y < raised.y:
					sole = raised
		var ankle := toe + sole * 0.55 * u
		ankle.y = maxf(ankle.y, 0.0)
		feet.append(ankle)
		feet.append(toe)
		feet.append(got.knees[n])
	_feet[i] = feet
	var firm := float(_firm[i])
	var seat := _settle(i, (got.hip as Vector3) * Vector3(1.0, float(r.capture_style.get("height", 1.0)), 1.0), got.pelvis_f, got.pelvis_u, dt, not blow.is_empty() or back >= 0.0, float(style.speed), SETTLE_LOW if r.boxing else _level_of(i, r, feet, got, spin, root, legs, dt))
	feet[0] = seat[0] + _reel_seat(i, float(r.manner.phase)) + play.sit(i, _gesture[i])
	var ride := Vector3.ZERO
	if not r.boxing and not leaving and blow.is_empty() and back < 0.0:
		# A passada gravada pode estar noutro apoio que o desenho.
		# Deslocar a bacia para a sola que ficou na lona e compensar
		# o giro do ombro durante a travessia, em escala de perna.
		var rear_up := smoothstep(0.003,0.041,feet[2].y/legs)
		var lead_up := smoothstep(0.003,0.041,feet[5].y/legs)
		# O pé sai da lona num quadro, o corpo não: o peso leva uns dois décimos para passar. Sem isso o
		# quadril dava um tranco a cada passinho, dez vezes o balanço de quem está parado.
		_load[i] = lerpf(float(_load[i]), (rear_up-lead_up)*firm*(1.0-float(_busy[i])), 1.0-exp(-dt*7.0))
		var weight := float(_load[i])
		var axis := spin.transposed() * (feet[5]-feet[2]) / legs
		axis.y = 0.0
		var travel := axis.limit_length(0.77) * weight * 0.030
		travel.y = -absf(weight)*0.014
		feet[0] += travel
		feet[0] += _rhythm(i, r, float(style.speed), dt) * firm * (1.0 - float(_busy[i]))
		if float(walk.lift[0]) + float(walk.lift[1]) < 0.02:
			# Só a postura: a conta é dos dois pés no chão e chega devagar, para o passo não virar rebolado.
			_even[i] = (_even[i] as Vector3).lerp(_share(feet, seat[1], seat[2], spin, root, legs), 1.0 - exp(-dt * SHARE_RATE))
		feet[0] += (_even[i] as Vector3) * firm * (1.0 - float(_busy[i]))
		pose[NECK] = (pose[NECK] + Vector3(_lean[i].x, 0.0, _lean[i].y) * firm * (1.0 - float(_busy[i]))).normalized()
		# A bacia vira com os pés e o peito vai atrás dela: quem pisa vira o corpo junto, e não desliza de frente como um boneco.
		var turned := walk.twist * firm * (1.0 - float(_busy[i]))
		seat[1] = Vector3(seat[1]).rotated(Vector3.UP,-turned)
		seat[2] = Vector3(seat[2]).rotated(Vector3.UP,-turned)
		pose[CHEST_F] = pose[CHEST_F].rotated(Vector3.UP,-turned*0.55)
		# O corpo mora em cima dos pés: eles ficam e ele espera, eles passam e ele vai junto. Solto do passo, o quadril deslizava
		# em velocidade constante e o pé chegava atrasado.
		var mid := spin.transposed() * ((feet[2]+feet[5])*0.5 - root) / legs
		var stray := (feet[0] - mid) * Vector3(1,0,1)
		_over[i] = (_over[i] as Vector3).lerp(Vector3(clampf(stray.x,-0.11,0.05),0.0,clampf(stray.z,-0.05,0.05)), 1.0-exp(-dt*0.8))
		ride = ((_over[i] as Vector3) - stray).limit_length(0.24) * ON_FEET * firm * (1.0-float(_busy[i]))
		seat[2] = Vector3(seat[2]).rotated(Vector3.RIGHT,0.040*weight)
		pose[CHEST_F] = pose[CHEST_F].rotated(Vector3.UP,0.069*weight)
		pose[NECK] = (pose[NECK]-travel*0.47).normalized()
	else:
		_give[i] = move_toward(float(_give[i]), 0.0, dt * 0.9)
		_load[i] = move_toward(float(_load[i]), 0.0, dt * 5.0)
	# O peso chega ao outro pé sem tranco: a soma do passo, da carga e do ritmo passa por um freio só. No golpe o
	# quadril é o motor e o freio solta.
	var agile := 1.0 if r.boxing or leaving else maxf(float(_busy[i]), 1.0 - firm)
	if _berth[i].is_finite() and agile < 1.0:
		var pull := 1.0 - exp(-dt / maxf(0.0001, SETTLE_BRAKE * (1.0 - agile)))
		# Sem avanço a perna de apoio recebe o peso antes de a bacia
		# acompanhar a troca de lado. Ao acelerar, soltar só esse atraso.
		var planted := 1.0 - smoothstep(0.08, 0.63, walk._speed.length())
		var wait := SETTLE_BRAKE * (1.0 - agile) * (1.0 + 0.53 * planted * (1.0 - agile))
		var smooth: Vector3 = _berth[i].lerp(feet[0], 1.0 - exp(-dt / maxf(0.0001, wait)))
		smooth.y = lerpf(_berth[i].y, feet[0].y, pull)
		feet[0] = smooth
	_berth[i] = feet[0]
	_ride[i] = (_ride[i] as Vector3).lerp(ride, 1.0 - exp(-dt / RIDE_BRAKE))
	feet[0] += _ride[i]
	walk.ride = spin * (_ride[i] as Vector3) * legs
	_feet[i] = feet
	pose[HIP_F] = _toward(pose[HIP_F], seat[1], firm)
	pose[HIP_U] = _toward(pose[HIP_U], seat[2], firm)
	# O peito acompanha o balanço de quem pisa sem perder a postura da escola.
	var neck: Vector3 = got.neck
	_sway[i] = neck if _sway[i] == Vector3.ZERO else (_sway[i] as Vector3).lerp(neck, 1.0 - exp(-dt * 0.8))
	pose[NECK] = (pose[NECK] + (neck - (_sway[i] as Vector3)) * lerpf(0.26, 0.6, float(_busy[i])) * firm).normalized()
	if firm > 0.02 and not leaving:
		# O cérebro continua dos pés que estão na tela, com a bola do pé no mesmo lugar: o calcanhar é que assenta.
		for n in 2:
			var sd: String = sides[n]
			if float(r._free_w[sd]) > 0.01:
				continue
			var toe := feet[2 + n * 3]
			var flat := (j[sd + "_toe"] as Vector2).x - (j[sd + "_an"] as Vector2).x
			var spot := Vector2(toe.x - flat, toe.z - float(r.pose.get("zz", 0.0)) - (0.12 if sd == "nl" else -0.12) * u)
			r.tread[sd] = Vector2(float(r.feet[sd]), float(r.feet_depth[sd])).lerp(spot, firm)
	_plant(r, j, feet, firm)


## A altura em que este atleta leva a bacia, em pernas: a que deixa o joelho menos dobrado no ângulo da escola dele (`KNEES`). Ela só
## é refeita com os dois pés no chão e chega devagar: quem anda na guarda leva a bacia no mesmo nível e o joelho é que trabalha.
func _level_of(i: int, r: Rig2D, feet: PackedVector3Array, got: Dictionary, spin: Basis, root: Vector3, legs: float, dt: float) -> float:
	var walk := _walk[i]
	if float(_level_at[i]) < 0.0 or float(walk.lift[0]) + float(walk.lift[1]) < 0.02:
		var at: Vector3 = _berth[i] if _berth[i].is_finite() else got.hip
		var half := frame(got.pelvis_f, got.pelvis_u).z * HALF_HIP
		# `height` é o que a Oficina e o perfil do atleta real pedem: 1 é a escola, menos que isso é mais fundo.
		var bend := float(KNEES.get(r.family(), KNEES.mma)) * clampf(1.0 + (1.0 - float(r.capture_style.get("height", 1.0))) * 6.0, 0.55, 1.6)
		var bone := cos(deg_to_rad(maxf(11.0, bend)) * 0.5)
		var tall := INF
		for n in 2:
			var ankle := spin.transposed() * (feet[1 + 3 * n] - root) / legs
			var away := (at + half * (1.0 if n == 0 else -1.0) - ankle) * Vector3(1, 0, 1)
			tall = minf(tall, ankle.y + sqrt(maxf(0.3, bone * bone - away.length_squared())))
		tall = clampf(tall, 0.74, 0.985)
		_level_at[i] = tall if float(_level_at[i]) < 0.0 else lerpf(float(_level_at[i]), tall, 1.0 - exp(-dt * LEVEL_RATE))
	return float(_level_at[i])


## O peso repartido: a bacia anda na linha dos pés até o joelho de trás dobrar só um pouco mais que o da frente. Com o calcanhar
## de trás leve e a bacia parada no meio, aquela perna dobrava o triplo da outra. No passo ela vai para cima do pé de apoio.
## `SHARE`: diferença entre as pernas, no quadrado da fração do osso, e quanto a bacia anda para trás e para a frente, em pernas.
func _share(feet: PackedVector3Array, front: Vector3, up: Vector3, spin: Basis, root: Vector3, legs: float) -> Vector3:
	var back := spin.transposed() * (feet[1] - root) / legs
	var lead := spin.transposed() * (feet[4] - root) / legs
	var line := (lead - back) * Vector3(1, 0, 1)
	if line.length() < 0.15:
		return Vector3.ZERO
	line = line.normalized()
	var half := frame(front, up).z * HALF_HIP
	var one := feet[0] + half - back
	var two := feet[0] - half - lead
	var open := (one - two).dot(line)
	if open < 0.08:
		return Vector3.ZERO
	return line * clampf((SHARE.x - one.length_squared() + two.length_squared()) / (2.0 * open), SHARE.y, SHARE.z)


## O pé de trás apoiado na bola: o calcanhar sobe, e sobe mais quando o joelho cede no balanço. Cansado ou com a
## perna machucada o pé assenta.
func _on_the_ball(i: int, r: Rig2D, sole: Vector3, tempo: float) -> Vector3:
	var lift := HEEL * float(FLAT.get(r.family(), 1.0)) * clampf(tempo, 0.80, 1.20) * (1.0 - 0.6 * float(r.winded)) * (1.0 - 0.7 * r.leg_dmg) * float(_firm[i])
	lift *= (0.80 + 0.20 * sin(float(_pulse[i]))) * (1.0 - 0.8 * float(_busy[i]))
	if sole.y > lift:
		# Parado, o calcanhar do boxeador gravado baixa até o da escola deste atleta; no passo ele é o do passo.
		lift = lerpf(lift, sole.y, maxf(float(_busy[i]), smoothstep(0.0, 0.35, float(_walk[i].lift[0]))))
	var flat := Vector3(sole.x, 0.0, sole.z)
	return flat.normalized() * sqrt(1.0 - lift * lift) + Vector3.UP * lift if flat.length_squared() > 0.0001 else sole


## A bacia da gravação, assentada. Fora do golpe ela fica perto de onde mora na guarda: sai o rebolado de quem
## foi gravado quicando e o tremor de cada troca de trecho. No golpe volta inteira, porque ali o quadril é o motor.
func _settle(i: int, hip: Vector3, front: Vector3, up: Vector3, dt: float, striking: bool, tempo: float, least := SETTLE_LOW) -> Array:
	var raw := PackedVector3Array([hip, front, up])
	if _home[i].size() != 3 or not _walk[i].live() or float(_firm[i]) < 0.02:
		_home[i] = raw.duplicate()
		_near[i] = raw.duplicate()
		_busy[i] = 1.0 if striking else 0.0
		return [hip, front, up]
	var busy := float(_busy[i])
	busy = lerpf(busy, 1.0 if striking else 0.0, 1.0 - exp(-dt * (22.0 if striking else 5.0)))
	_busy[i] = busy
	# Devagar: a postura. Depressa: o gesto, sem o estalo da troca de trecho.
	var slow := 1.0 - exp(-dt / lerpf(1.15, 0.30, busy))
	var fast := 1.0 - exp(-dt / lerpf(0.11, 0.022, busy))
	var out := []
	# Guarda mais solta (caratê, taekwondo) quica mais que a plantada do muay thai.
	var loose := clampf((tempo - 0.9) / 0.4, 0.0, 1.0)
	for n in 3:
		_home[i][n] = _home[i][n].lerp(raw[n], slow)
		_near[i][n] = _near[i][n].lerp(raw[n], fast)
		var off := _near[i][n] - _home[i][n]
		if n == 0:
			var keep := lerpf(lerpf(SETTLE_SLIDE, 0.48, loose), 1.0, busy)
			var bob := lerpf(lerpf(SETTLE_BOB, 0.74, loose), 1.0, busy)
			var at := _home[i][n] + Vector3(off.x * keep, off.y * bob, off.z * keep)
			# A altura é a da base do atleta; da gravação fica o balanço. Quem afunda de propósito (wrestler, entrada de
			# queda) chega pelo `crouch` do lance, não por aqui.
			var tall := least + clampf((_home[i][n].y - SETTLE_MEAN) * 0.5, -SETTLE_DRIFT, SETTLE_DRIFT) + off.y * bob
			at.y = lerpf(at.y, tall, 1.0 - 0.6 * busy)
			out.append(at)
		else:
			out.append((_home[i][n] + off * lerpf(SETTLE_TURN, 1.0, busy)).normalized())
	return out


## O ritmo de quem espera a hora: os joelhos cedem e devolvem, o peso passa de um pé ao outro e a cabeça sai da
## linha. Na gravação a bacia sobe e desce 0,031 perna e a cabeça anda 0,105 para os lados; assentada a guarda,
## sobrava menos da metade. Cansado, o atleta quica menos e pesa mais nos pés.
func _rhythm(i: int, r: Rig2D, tempo: float, dt: float) -> Vector3:
	var own := float(r.manner.phase)
	var fresh := 1.0 - 0.55 * float(r.winded)
	var t := float(_pulse[i]) + dt * TAU * RHYTHM * tempo * lerpf(0.82, 1.0, fresh)
	_pulse[i] = t
	# Ninguém quica como metrônomo: a força do balanço vem e vai em trechos de alguns segundos.
	var mood := 0.62 + 0.24 * sin(t * 0.113 + own * 5.0) + 0.14 * sin(t * 0.271 + own * 3.0)
	var heavy := 0.55 if r.family() in ["wrestler", "greco", "sumo"] else 1.0
	# Quando um pé já está no ar, a transferência calculada pelo
	# apoio leva a bacia. O pulso independente continua no tronco,
	# sem somar uma segunda passada à que o atleta já está dando.
	var loaded := smoothstep(0.02, 0.72, absf(float(_load[i])))
	var dip := (0.5 - 0.5 * cos(t)) * RHYTHM_DIP * mood * fresh * heavy * (1.0 - 0.34 * loaded) * float(r.capture_style.get("bounce", 1.0))
	var shift := sin(t * 0.5 + own) * 0.6 + sin(t * 0.193 + own * 2.0) * 0.4
	var side := sin(t * 0.37 + own * 4.0) * 0.6 + sin(t * 0.151 + own) * 0.4
	_lean[i] = Vector2(shift * 0.035, side * RHYTHM_LEAN) * mood * (0.6 + 0.4 * fresh)
	_give[i] = move_toward(float(_give[i]), dip * (1.0 - float(_busy[i])), dt * 0.9)
	var balance := lerpf(0.86, 1.30, mood) * lerpf(0.55, 1.0, fresh) * (1.0 - 0.30 * loaded)
	return Vector3(shift * 0.023 * balance - CENTER, 0.0, side * 0.019 * balance)


## O tronco da guarda gravada, assentado: o peito e o prumo balançam menos que os de quem treinava sozinho.
## Vale só para o ciclo da guarda; o golpe gravado entra depois, inteiro.
func _quiet(i: int, pose: PackedVector3Array, dt: float) -> PackedVector3Array:
	if _trunk_home[i].size() != pose.size() or _out[i].is_empty():
		_trunk_home[i] = pose.duplicate()
		_trunk_near[i] = pose.duplicate()
		return pose
	var slow := 1.0 - exp(-dt / 1.2)
	var fast := 1.0 - exp(-dt / 0.085)
	for n: int in [HIP, HIP_F, HIP_U, CHEST_F, CHEST_U, HEAD_F, HEAD_U, NECK]:
		_trunk_home[i][n] = _trunk_home[i][n].lerp(pose[n], slow)
		_trunk_near[i][n] = _trunk_near[i][n].lerp(pose[n], fast)
		var at := _trunk_home[i][n] + (_trunk_near[i][n] - _trunk_home[i][n]) * SETTLE_CHEST
		pose[n] = at if n == HIP else at.normalized()
	return pose


## Ondas lentas do cambaleio: lado, frente e joelho. Cada atleta tem a sua fase.
func _reel_waves(i: int, phase: float) -> Vector3:
	var t := float(_reel_t[i])
	return Vector3(sin(t * 2.9 + phase * 5.0), sin(t * 4.3 + phase * 3.0 + 1.1), sin(t * 1.7 + phase))


## Balançado, a bacia afunda (o joelho cede) e passeia sobre os pés. Em pernas, no eixo do atleta.
func _reel_seat(i: int, phase: float) -> Vector3:
	var k := float(_reel[i])
	if k <= 0.001:
		return Vector3.ZERO
	var w := _reel_waves(i, phase)
	return Vector3(-0.030 * k + 0.028 * k * w.z, -REEL_SINK * k * (0.62 + 0.38 * maxf(0.0, w.y)), REEL_DRIFT * k * w.x)


## O corpo de quem sentiu o golpe: o tronco pende para a frente e oscila para os lados, a cabeça cai, as
## mãos descem. Entra na pose gravada, antes da emenda dos lances, então a reprise repete o mesmo quadro.
func _stagger(i: int, pose: PackedVector3Array, phase: float, weight: float) -> PackedVector3Array:
	var k := float(_reel[i]) * weight
	var dip := float(_dip[i]) * weight
	if k <= 0.001 and dip <= 0.001:
		return pose
	var w := _reel_waves(i, phase)
	var roll := deg_to_rad(REEL_ROLL * w.x + 0.4 * REEL_ROLL * w.z) * k
	var bow := deg_to_rad(REEL_BOW * (0.7 + 0.3 * w.y)) * k
	# Inclinar para a frente é girar em torno da direita do atleta; tombar, em torno da frente.
	var trunk := Basis(Vector3(1, 0, 0), roll) * Basis(Vector3(0, 0, -1), bow)
	for n: int in [CHEST_F, CHEST_U, NECK]:
		pose[n] = (trunk * pose[n]).normalized()
	var half := Basis(Vector3(1, 0, 0), roll * 0.4) * Basis(Vector3(0, 0, -1), bow * 0.3)
	for n: int in [HIP_F, HIP_U]:
		pose[n] = (half * pose[n]).normalized()
	var nod := Basis(Vector3(1, 0, 0), roll * 1.6 + deg_to_rad(6.0 * w.z) * k) * Basis(Vector3(0, 0, -1), bow + deg_to_rad(REEL_NOD) * k)
	for n: int in [HEAD_F, HEAD_U]:
		pose[n] = (nod * pose[n]).normalized()
	# As mãos saem do queixo: o antebraço desce para a frente do peito e o cotovelo abre.
	var low := REEL_HANDS * minf(1.0, k + 0.45 * dip)
	for n: int in [R_FORE, L_FORE]:
		var out := 0.16 if n == R_FORE else -0.16
		pose[n] = _toward(pose[n], Vector3(0.80, -0.10 + 0.12 * w.y, out).normalized(), low)
	for n: int in [R_UP, L_UP]:
		pose[n] = _toward(pose[n], Vector3(0.10, -1.0, 0.0).normalized(), low * 0.5)
	return pose


## O pé (0 o de trás, 1 o da frente) está preso na lona neste quadro? Para as provas.
func resting(i: int, n: int) -> bool:
	return not bool(_aloft[i][n]) and (float(_firm[i]) < 0.02 or (_feet[i].size() == 7 and bool(_walk[i]._held[n])))


## O golpe de corpo inteiro (`strike_flow_3d.gd`) tem os pés dele: diz aqui qual deles não está preso na lona agora.
func aloft(i: int, rear: bool, front: bool) -> void:
	_aloft[i] = [rear, front]


static func _plant(r: Rig2D, j: Dictionary, feet: PackedVector3Array, firm: float) -> void:
	if feet.size() != 7 or firm <= 0.0:
		return
	for n in 2:
		var sd := (r.rear() if n == 0 else r.lead()) + "l"
		var ankle := feet[1 + n * 3]
		var toe := feet[2 + n * 3]
		j[sd + "_an"] = (j[sd + "_an"] as Vector2).lerp(Vector2(ankle.x, float(j.gy) - ankle.y), firm)
		j[sd + "_toe"] = (j[sd + "_toe"] as Vector2).lerp(Vector2(toe.x, float(j.gy) - toe.y), firm)


## Quanto o golpe levou cada corpo do lugar, em U, e a pressa do passo que o recompõe (`reel_3d.gd`).
var sway: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var urge: Array[float] = [0.0, 0.0]


## Outra camada pisou com este atleta: a passada assume a partir destes pés (pontas de trás e da frente).
func stand_at(i: int, rear: Vector3, front: Vector3, u: float) -> void:
	if _walk[i].live():
		_walk[i].adopt(rear, front, 0.45 * u)


func clear() -> void:
	for i in 2:
		_out[i] = PackedVector3Array()
		_rest[i] = PackedVector3Array()
		_key[i] = ""
		_w[i] = 0.0
		_strike[i] = Vector2.ZERO
		_left[i] = Vector2.ZERO
		_gap[i] = PackedVector3Array()
		_shown[i] = PackedVector3Array()
		_fresh[i] = false
		_cold[i] = true
		_walk[i].reset()
		_firm[i] = 0.0
		_feet[i] = PackedVector3Array()
		_home[i] = PackedVector3Array()
		_trunk_home[i] = PackedVector3Array()
		_reel[i] = 0.0
		_reel_t[i] = 0.0
		_dip[i] = 0.0
		_give[i] = 0.0
		_slack[i] = 0.0
		_even[i] = Vector3.ZERO
		_level_at[i] = -1.0
		_load[i] = 0.0
		_berth[i] = Vector3.INF
		_tall[i] = [-1.0, 0.0, 0.0, 0.0]
		_hunch[i] = 0.0
		_gesture[i] = [0, 0.0, 0.0, 0.0]
		play.reset(i)


## Pose gravada deste instante, já misturada (ciclo de guarda, golpe e troca de trecho), no eixo do
## atleta. `w` é quanto ela manda no corpo; `strike` quanto o golpe gravado manda nela.
func sample(i: int, r: Rig2D, j: Dictionary, cue: Dictionary, delta: float, facing := 0.0, hurt := 0.0, felt := 0.0, foe: Rig2D = null) -> Dictionary:
	if not ready():
		return {}
	# Quem sentiu o golpe demora a se recompor: o corpo entra no cambaleio em décimos e sai devagar.
	_reel[i] = hurt if _cold[i] else lerpf(float(_reel[i]), hurt, 1.0 - exp(-maxf(delta, 0.0) * (4.0 if hurt > float(_reel[i]) else 1.6)))
	_dip[i] = felt if _cold[i] else lerpf(float(_dip[i]), felt, 1.0 - exp(-maxf(delta, 0.0) * (11.0 if felt > float(_dip[i]) else 3.2)))
	var depth := (float(j.gy) - float(j.hip.y)) / float(j.U)
	# A passada larga abaixa o desenho uns 20 cm: isso não é mergulho, e soltar os pés aí só fazia afundar mais.
	var goal := smoothstep(1.35, 2.30, depth) * (1.0 - smoothstep(0.04, 0.35, float(r.pose.get("fall_mix", 0.0))))
	var kind := String(cue.get("type", ""))
	_walk[i].roaming = cue.get("pos", "") == "solto" and kind in ["", "move", "estudo", "finta", "pausa"]
	if cue.is_empty() or r.ko or cue.get("pos", "") != "solto" or kind not in ["", "golpe", "move", "estudo", "finta", "pausa"] or not r.plant:
		goal = 0.0
	var mine := int(cue.get("side", -1)) == i
	var p := clampf(float(cue.get("p", 0.0)), 0.0, 1.0)
	# O mesmo golpe duas vezes seguidas também é troca de lance.
	var again: bool = p < float(_phase[i]) - 0.2
	_phase[i] = p
	_round[i] = int(_round[i]) + int(again)
	if float(_face[i]) != r.dir:
		# De costas para onde estava: quem emenda a virada é o giro do corpo inteiro.
		_face[i] = r.dir
		_shown[i] = PackedVector3Array()
		_gap[i] = PackedVector3Array()
	var at := clampf(float(cue.get("at", 0.4)), 0.05, 0.95)
	var name := ""
	var elbow := ""
	_arm_phase[i] = 1.0
	if kind == "golpe" and mine:
		if not r.boxing and not AppSettings.reduce_motion and cue.pos=="solto" and String(cue.code).ends_with("a") and String(cue.k) not in FightStage2D.SPINS:
			_arm_phase[i] = clampf(p/(at*0.69),0.0,1.0)
		name = strike_of(String(cue.k), String(cue.code), String(cue.zone))
		if String(cue.code).ends_with("e") and String(cue.k) not in ["cotovelada_giratoria"]:
			elbow = "gancho" if String(cue.code).begins_with("L") else "gancho_tras"
		if elbow != "":
			# Cotovelo: o braço é da coreografia, mas quem pisa e gira o quadril é o gancho gravado.
			goal *= 1.0 - 0.45 * smoothstep(0.0, at * 0.5, p) * (1.0 - smoothstep(0.72, 1.0, p))
		elif name == "" and kick_of(String(cue.k), String(cue.code)) == "":
			# Joelho e chute sem gravação: o corpo inteiro é da coreografia do golpe.
			goal *= 1.0 - 0.82 * smoothstep(0.0, at * 0.5, p) * (1.0 - smoothstep(0.72, 1.0, p))
	var now := float((cue.rhythm as Vector2)[i]) if cue.has("rhythm") else 0.0
	var dt := delta
	if cue.has("rhythm"):
		# O tempo vem do relógio da própria luta: a mesma cena dá a mesma pose em qualquer cadência.
		dt = clampf(absf(now - float(_clock[i])) / maxf(0.4, float(r.manner.tempo)), 0.0, 0.1)
	_clock[i] = now
	_reel_t[i] = now if cue.has("rhythm") else float(_reel_t[i]) + delta
	_step[i] = maxf(dt, delta)
	_tall[i][1] = float(_step[i])
	_tall[i][3] = lerpf(float(_tall[i][3]), smoothstep(SETTLE_PACE.x, SETTLE_PACE.y, _walk[i]._speed.length()) if _walk[i].live() else 0.0, 1.0 - exp(-4.0 * float(_step[i])))
	_w[i] = goal if _cold[i] else lerpf(float(_w[i]), goal, 1.0 - exp(-maxf(dt, delta * 0.2) * (9.0 if goal < float(_w[i]) else 5.0)))
	var middle := (((j.nl_an as Vector2).x + (j.fl_an as Vector2).x) * 0.5 - (j.hip as Vector2).x) * r.dir / float(j.U)
	middle = clampf(middle, -0.6, 0.6) * (1.0 - maxf((_strike[i] as Vector2).x, (_strike[i] as Vector2).y))
	_mid[i] = middle if _cold[i] else lerpf(float(_mid[i]), middle, 1.0 - exp(-maxf(dt, delta * 0.2) * 7.0))
	if foe != null:
		var room := smoothstep(RELAX.x, RELAX.y, absf(foe.px - r.px) / float(j.U))
		if kind == "golpe" and not mine:
			# O golpe já saiu do outro lado: a guarda sobe antes de ele chegar, mesmo de longe.
			room *= 1.0 - 0.85 * smoothstep(0.10, 0.70, p / at) * (1.0 - smoothstep(lerpf(at, 1.0, 0.35), 1.0, p))
		elif kind == "golpe":
			# A mão que bateu volta ao queixo e só depois descansa: direto do soco para o peito ela freava num tranco.
			room *= 1.0 - smoothstep(0.0, at * 0.8, p)
		# As mãos sobem depressa quando a distância fecha e descem sem pressa.
		_slack[i] = room if _cold[i] else lerpf(float(_slack[i]), room, 1.0 - exp(-dt * (8.0 if room < float(_slack[i]) else 2.6)))
	_cold[i] = false
	if float(_w[i]) < 0.004:
		_out[i] = PackedVector3Array()
		_gap[i] = PackedVector3Array()
		_shown[i] = PackedVector3Array()
		_walk[i].reset()
		_firm[i] = 0.0
		_feet[i] = PackedVector3Array()
		return {}
	var style := _style_of(r)
	var beat := now * 60.0 * float(style.speed)
	var idle: Array = style.idle
	var seed := float(r.manner.phase)
	var first := clip(String(idle[0]))
	var pose := _level(first, read(first, beat + seed * 37.0, true))
	if idle.size() > 1:
		# A guarda alterna entre duas gravações, sem ciclo que o olho decore.
		var slow := now * 0.17 + seed
		var turn := smoothstep(0.42, 0.58, 0.5 + 0.32 * sin(slow * 2.1) + 0.24 * sin(slow * 3.7 + 1.3))
		if turn > 0.001:
			var second := clip(String(idle[1]))
			pose = mix(pose, _level(second, read(second, beat + seed * 53.0, true)), turn)
	pose = _quiet(i, pose, dt)
	var curl := 0.0 if r.boxing or kind == "golpe" else 1.0
	_hunch[i] = lerpf(float(_hunch[i]), curl, 1.0 - exp(-dt * (3.0 if curl > float(_hunch[i]) else 16.0)))
	var bend := Basis(Vector3(0, 0, -1), deg_to_rad(HUNCH) * float(_hunch[i]))
	for n: int in [NECK, CHEST_F, CHEST_U, HEAD_U]:
		pose[n] = bend * pose[n]
	_gesture[i] = play.pick(i, r, foe, cue, delta, maxf(float(_reel[i]), float(_dip[i])))
	var strike := 0.0
	var key := "guarda"
	var blow := {}
	if name != "":
		var seconds := clampf(float(cue.get("seconds", 0.42)), 0.2, 1.2)
		var c := _take(i, name, cue)
		# Golpe curto não dá tempo de armar tudo: a gravação entra mais devagar e a mão desce menos.
		var windup := lerpf(0.95, 0.62, smoothstep(0.16, 0.36, at * seconds))
		strike = smoothstep(0.0, at * windup, p) * (1.0 - smoothstep(lerpf(at, 1.0, 0.16), 1.0, p))
		# Pelo mesmo motivo o golpe curto usa só o trecho final da armação, e quem acerta alguma
		# coisa perde velocidade ali: a gravação é de soco no ar.
		var step := (p - at) * seconds * 60.0
		if step < 0.0:
			step *= lerpf(0.72, 1.0, smoothstep(0.16, 0.36, at * seconds))
		elif bool(cue.get("hit", false)) or String(cue.get("defense", "")) in ["block", "cover", "guard", "parry", "shell"]:
			step *= 0.68
		if p > 0.015:
			blow = {"name": name, "pick": _seed(i, cue), "step": step * 0.5, "key": "%s%d-%d" % [cue.k, _seed(i, cue), _round[i]]}
			if not String(cue.k).begins_with("jab"):
				blow.drive = smoothstep(at * 0.30, at * 0.88, p) * (1.0 - smoothstep(lerpf(at, 1.0, 0.18), lerpf(at, 1.0, 0.75), p))
				blow.pivot = 1 if String(cue.code).begins_with("L") else 0
		_stand(i, r, j, pose, blow, goal if name != "" or kind != "golpe" or not mine else 0.0, dt, facing, style)
		var filmed := read(c, float(c.hit) + step, false)
		if r.video_motion and not AppSettings.reduce_motion and VideoMotion.enabled():
			filmed = VideoMotion.spatial(filmed, name, p, at)
		pose = mix(pose, filmed, strike)
		if blow.has("drive") and not r.boxing:
			# A bacia chega primeiro e o ombro vem atrás.
			var lead_in := deg_to_rad(DRIVE_HIP) * float(blow.drive) * (-1.0 if int(blow.pivot) == 1 else 1.0)
			for n: int in [HIP_F, HIP_U]:
				pose[n] = pose[n].rotated(Vector3.UP, lead_in)
		key = "%s%d" % [cue.k, i]
	elif elbow != "":
		if p > 0.015:
			var seconds := clampf(float(cue.get("seconds", 0.42)), 0.2, 1.2)
			blow = {"name": elbow, "pick": _seed(i, cue), "step": (p - at) * seconds * 30.0 * 0.8, "key": "%s%d-%d" % [cue.k, _seed(i, cue), _round[i]]}
		_stand(i, r, j, pose, blow, 1.0 if goal > 0.0 else 0.0, dt, facing, style)
	else:
		# Depois do chute a própria pessoa gravada recolhe a base.
		_stand(i, r, j, pose, blow, goal, dt, facing, style, smoothstep(0.10, 0.24, p - at) if kind == "golpe" and mine else -1.0)
		var shot := kick(i, r, cue, facing)
		if not shot.is_empty():
			pose = _lean_back(pose, shot)
	if name == "":
		pose = play.apply(i, pose, _gesture[i], get_script())
	pose = _stagger(i, pose, float(r.manner.phase), 1.0 - 0.6 * strike)
	# Quando o lance muda de repente, a diferença some aos poucos em vez de saltar.
	var hands := Vector2.ZERO
	if name != "":
		hands = Vector2(strike, 0.0) if String(cue.code).begins_with("L") else Vector2(0.0, strike)
	var scene := "%s%s%s" % [kind, cue.get("side", -1), cue.get("k", "")]
	var turned_page: bool = (key != _key[i] or (again and name != "")) and not _out[i].is_empty()
	# Quem recebe também muda de pose quando o lance troca, mesmo sem sair da guarda.
	_fresh[i] = (turned_page or again or scene != _scene[i]) and not _out[i].is_empty()
	_scene[i] = scene
	if turned_page:
		_left[i] = _strike[i] - hands
		var rest := PackedVector3Array()
		rest.resize(UPPER)
		for v in UPPER:
			rest[v] = _out[i][v] - pose[v]
		_rest[i] = rest
	_key[i] = key
	var fade := exp(-dt / 0.055)
	_left[i] = (_left[i] as Vector2) * fade
	hands = (hands + (_left[i] as Vector2)).clamp(Vector2.ZERO, Vector2.ONE)
	if _gap[i].size() == 5:
		for v in 5:
			_gap[i][v] *= fade
			if v >= 3 and _arm_phase[i]<1.0:
				_gap[i][v] *= 1.0-smoothstep(0.48,1.0,_arm_phase[i])
		if _gap[i][1].length_squared() + _gap[i][3].length_squared() + _gap[i][4].length_squared() < 0.00001:
			_gap[i] = PackedVector3Array()
	if not _rest[i].is_empty():
		var rest := _rest[i]
		var size := 0.0
		for v in UPPER:
			rest[v] = rest[v] * fade
			size = maxf(size, rest[v].length_squared())
			var q: Vector3 = pose[v] + rest[v]
			pose[v] = q if v == 0 else q.normalized()
		_rest[i] = rest if size >= 0.00004 else PackedVector3Array()
	_out[i] = pose
	_strike[i] = hands
	return _sheet(i, r, hands, name, cue, style)


## Cada gravação tem a inclinação de quem foi gravado. Aqui o tronco volta para o prumo, com o balanço
## um pouco menor, e quem decide o quanto ele se curva é a escola do lutador (`lean`).
static func _level(c: Dictionary, pose: PackedVector3Array) -> PackedVector3Array:
	var m: Array = c.mean
	var usual := atan2(float(m[AT[NECK]]), float(m[AT[NECK] + 1]))
	var now := atan2(pose[NECK].x, pose[NECK].y)
	var back := Basis(Vector3(0, 0, 1), usual + 0.3 * (now - usual))
	var half := Basis(Vector3(0, 0, 1), 0.45 * (usual + 0.3 * (now - usual)))
	for n: int in [NECK, CHEST_F, CHEST_U]:
		pose[n] = back * pose[n]
	for n: int in [HIP_F, HIP_U]:
		pose[n] = half * pose[n]
	return pose


static func _mean(name: String) -> Vector3:
	var m: Array = clip(name).mean
	return Vector3(m[0], m[1], m[2])


## Do eixo do atleta para o palco. `south`: canhoto, com o espelho da gravação.
static func world(v: Vector3, dir: float, south: bool, turn := 0.0) -> Vector3:
	var w := Vector3(dir * v.x, v.y, dir * (-v.z if south else v.z))
	return w if turn == 0.0 else w.rotated(Vector3.UP, turn)


static func frame(f: Vector3, u: Vector3) -> Basis:
	var y := u.normalized()
	var x := (f - y * y.dot(f)).normalized()
	return Basis(x, y, x.cross(y))


## Inclinação da escola. Quem luta ereto fica mais alto que os outros, mas ninguém recebe soco com o tronco a prumo.
static func _school(lean: float) -> float:
	return lean if lean >= 0.0 else lean * 0.55


## Aplica o tronco gravado nas juntas do desenho, antes das correções de contato. O que a luta pede
## fora da postura neutra (agachar, cambalear, dobrar com o golpe no corpo) continua por cima.
static func torso(r: Rig2D, j: Dictionary, cap: Dictionary) -> void:
	var u := float(j.U)
	var w := float(cap.w)
	var south := (r.lead() == "n") == (r.dir > 0.0)
	cap.south = south
	var pose: PackedVector3Array = cap.pose
	var style: Dictionary = cap.style
	var strike := float(cap.strike)
	var stance := r.stance()
	var extra := deg_to_rad(float(r.pose.get("torso", 0.0)) - float(stance.get("torso", 0.0))) * 0.75 * (1.0 - 0.8 * strike)
	extra += deg_to_rad(PLUMB + _school(float(style.lean)) + 5.0 * r.winded) * (1.0 - 0.6 * strike)
	extra = clampf(extra, -0.9, 1.2)
	var blade := deg_to_rad(float(style.blade)) * (1.0 - strike)
	# Inclinar para a frente é girar em torno da direita do atleta.
	var blade_turn := Basis(Vector3.UP, -blade)
	# Uma gravação já baixa, somada à inclinação da escola e ao mergulho
	# de estudo, deixava o pescoço além do pé da frente. Amortecer só
	# a parte excedente da guarda. O golpe e a esquiva ainda usam o arco
	# próprio. A rotação mantém o comprimento e acompanha o peitoral.
	var axis := blade_turn * pose[NECK]
	var limit := deg_to_rad(13.0 + clampf(float(style.lean),0.0,9.0))
	var excess := atan2(axis.x,axis.y) + extra - limit
	if excess > 0.0 and not r.boxing:
		var squat := float(r.pose.get("crouch",0.0))-float(stance.get("crouch",0.0))
		# Quem acabou de levar o golpe dobra de verdade: o freio da guarda solta e volta com a dor.
		var free := (1.0-smoothstep(.05,.36,squat))*(1.0-smoothstep(.04,.61,strike))*(1.0-smoothstep(.10,.60,float(r.wince)))
		var range_rad := deg_to_rad(4.0)
		extra -= free * (excess-range_rad*tanh(excess/range_rad))
	if cap.low and strike > 0.0:
		# Soco no corpo: o tronco gravado deita sobre o alvo. A altura sai do joelho (`FightView3D.LOW_HIP`).
		var lying := atan2(axis.x, axis.y) + extra
		extra -= maxf(0.0, lying - deg_to_rad(LOW_LEAN)) * strike
	var bow := Basis(Vector3.FORWARD, extra) * blade_turn
	var legs := (r.thigh_length + r.shin_length) * u
	var shift: Vector3 = (pose[HIP] - (cap.mean as Vector3)) * legs * 0.8 * w
	shift.y = clampf(shift.y, -0.5 * u, 0.12 * u)
	var turn := float(cap.turn)
	var firm := float(cap.firm)
	var hip3 := world(shift, r.dir, south, turn)
	if firm > 0.0:
		var over: Vector3 = (cap.feet as PackedVector3Array)[0]
		hip3 = hip3.lerp(world(Vector3(over.x * legs, 0.0, over.z * legs), r.dir, south, turn), firm)
	var hip: Vector2 = j.hip + Vector2(hip3.x + float(cap.mid) * u * r.dir * w * 0.6 * (1.0 - firm), -hip3.y)
	if strike > 0.0:
		# O desenho afunda o quadril para o braço chegar. O golpe gravado já traz a própria altura:
		# o joelho fica solto, sem virar afundo, até onde as pernas abertas permitem.
		var base := r.joints_for(stance)
		var tall := maxf((base.nl_an as Vector2).y, (base.fl_an as Vector2).y) - (0.42 * u if cap.low else 0.0)
		for foot: Vector2 in [j.nl_an, j.fl_an]:
			var apart := foot.x - hip.x
			tall = minf(tall, sqrt(maxf(0.01, legs * legs * 0.97 - apart * apart)))
		var floor_y := maxf((j.nl_an as Vector2).y, (j.fl_an as Vector2).y)
		hip.y = lerpf(hip.y, minf(hip.y, floor_y - tall - shift.y), strike * w * 0.85)
	# A bacia encaixa por baixo do tronco curvado. Solta, ela ficava empinada e a cintura quebrava para dentro.
	var half := Basis(Vector3(0, 0, -1), extra * 0.45 - deg_to_rad(TILT) * (1.0 - 0.7 * strike)) * Basis(Vector3.UP, -blade * 0.7)
	var pelvis := frame(world(half * pose[HIP_F], r.dir, south, turn), world(half * pose[HIP_U], r.dir, south, turn))
	# Parado na guarda o joelho só cede um pouco. Quem luta agachado de verdade já tem a base baixa (`BASES`).
	var sunk := float(r.pose.get("crouch", 0.0)) - float(stance.get("crouch", 0.0))
	var ease := (1.0 - strike) * w * (1.0 - smoothstep(0.07, 0.32, sunk)) * (1.0 - 0.30 * r.winded)
	if ease > 0.0:
		# Peso no meio da base (`mid`, acima): com o quadril em cima do pé da frente só um joelho trabalhava, dobrado
		# como num agachamento.
		var stand := STAND if r.boxing else base_of(r).z
		var goal := INF
		var most := INF
		for foot: Vector2 in [j.nl_an, j.fl_an]:
			var apart := foot.x - hip.x
			goal = minf(goal, sqrt(maxf(0.01, legs * legs * stand - apart * apart)) + (float(j.gy) - foot.y))
			most = minf(most, sqrt(maxf(0.01, legs * legs * STRIDE - apart * apart)) + (float(j.gy) - foot.y))
		# A escola só levanta o desenho; quem luta agachado de verdade (`Movimento`) também desce até a altura dele.
		var aim := float(j.gy) - goal if r.capture_style.has("low") else minf(hip.y, float(j.gy) - goal)
		if firm > 0.0:
			goal = lerpf(goal, minf(goal * 1.14, legs * (cap.feet as PackedVector3Array)[0].y), firm)
			aim = float(j.gy) - goal if r.capture_style.has("low") else minf(hip.y, float(j.gy) - goal)
			if not r.boxing and (cap.feet as PackedVector3Array).size() == 7:
				# A altura é a que o passo mediu (`_level_of`). A perna que estica no meio de um passo só a puxa para baixo depois de o
				# calcanhar ter subido o que dá.
				var at := Vector3(hip.x, 0.0, float(r.pose.get("orbit", 0.0)) + float(r.pose.get("zz", 0.0)) + hip3.z)
				var far := _tallest(r, cap, at, pelvis, legs, 0.0) + HEEL_ROOM * legs
				aim = lerpf(aim, float(j.gy) - minf(legs * (cap.feet as PackedVector3Array)[0].y, far), firm)
				most = lerpf(most, far, firm)
		hip.y = float(j.gy) - _eased(cap, float(j.gy) - lerpf(hip.y, aim, ease), most, ease * firm, smoothstep(0.15, 0.6, r.wince), u)
		# A altura acima vem da perna mais esticada; o ritmo só cede a partir dela.
		hip.y += float(cap.get("give", 0.0)) * legs * ease * firm
	elif cap.has("tall"):
		cap.tall[0] = -1.0
		cap.tall[2] = 0.0
	var shot: Dictionary = cap.kick
	if not shot.is_empty():
		# Quem chuta gira sobre o pé de apoio: a bacia fica onde a gravação a deixou em relação à bola do pé.
		var ball: Vector2 = j[String(shot.brace) + "_toe"]
		var over: Vector3 = (shot.hip as Vector3) * legs
		hip += (Vector2(ball.x + over.x, ball.y - over.y) - hip).limit_length(1.1 * u) * float(shot.seat) * w
		var lane := float(r.feet_depth[shot.brace]) - float(r.pose.get("orbit", 0.0)) + (0.12 if shot.brace == "nl" else -0.12) * u
		hip3.z = lerpf(hip3.z, clampf(lane + over.z, -0.9 * u, 0.9 * u), float(shot.seat) * w)
	var span := (j.neck as Vector2).distance_to(j.hip)
	var spine := world(bow * pose[NECK], r.dir, south, turn)
	var neck := hip + Vector2(spine.x, -spine.y) * span
	var from := (j.neck as Vector2)
	neck = (from + hip - (j.hip as Vector2)).lerp(neck, w)
	var move := neck - from
	cap.hip_z = hip3.z
	cap.neck_z = hip3.z + spine.z * span * w
	var chest := frame(world(bow * pose[CHEST_F], r.dir, south, turn), world(bow * pose[CHEST_U], r.dir, south, turn))
	cap.chest = chest
	cap.pelvis = pelvis
	# Pescoço do peito até a base do crânio, com o queixo guardado.
	# Na guarda a cabeça vem um pouco à frente e os ombros sobem até perto do queixo (`TUCK`).
	var hunch := 0.0 if r.boxing else 1.0 - 0.45 * strike
	var stem := ((bow * pose[CHEST_U]).lerp(pose[HEAD_U], 0.55) + Vector3(0.10 + TUCK.x * hunch, 0, 0)).normalized()
	var s3 := world(stem, r.dir, south, turn)
	var reach := (j.head as Vector2).distance_to(from) * (1.0 - TUCK.y * hunch)
	var head := neck + Vector2(s3.x, -s3.y) * reach
	cap.head_z = float(cap.neck_z) + s3.z * reach * w
	j.head = (j.head as Vector2 + move).lerp(head, w * 0.85)
	j.waist += (hip - (j.hip as Vector2)).lerp(move, 0.47)
	j.hip = hip
	j.neck = neck
	j.sh += move
	for sd in ["na", "fa"]:
		j[sd + "_sh"] += move
		j[sd + "_el"] += move
		j[sd + "_wr"] += move


## Altura da bacia em que a perna mais esticada dobra `knee` graus. Cada coxa sai da própria ponta da bacia (`hw`, da malha) e o
## tornozelo está onde o pé pisou, na profundidade também: só com a distância do desenho o joelho sobrava ou travava.
static func _tallest(r: Rig2D, cap: Dictionary, at: Vector3, pelvis: Basis, legs: float, knee: float) -> float:
	var feet: PackedVector3Array = cap.feet
	var bone := legs * cos(deg_to_rad(knee) * 0.5)
	var out := INF
	for n in 2:
		var near := (r.rear() if n == 0 else r.lead()) == "n"
		var socket := pelvis.z * float(cap.get("hw", 0.13 * legs)) * (1.0 if near == (r.dir > 0.0) else -1.0)
		var away := (feet[1 + 3 * n] - at - socket) * Vector3(1, 0, 1)
		out = minf(out, feet[1 + 3 * n].y - socket.y + sqrt(maxf(0.01, bone * bone - away.length_squared())))
	return out


## Altura do quadril sem salto. O desenho sobe e desce a bacia num golpe só quando o pé vai longe ou volta: ela caía um
## palmo e voltava em três quadros. Aqui a perna estica um pouco mais (`most`) e o corpo desce e sobe na pressa de quem
## anda. `hold`: quanto o atleta está mesmo parado na guarda; no golpe e no mergulho vale a altura do lance.
## `felt`: a pancada que acabou de chegar, que dobra o joelho na hora.
static func _eased(cap: Dictionary, goal: float, most: float, hold: float, felt: float, u: float) -> float:
	var tall: Array = cap.get("tall", [])
	if tall.is_empty():
		return goal
	if not cap.has("rise"):
		# Na emenda de dois lances o corpo é montado duas vezes no mesmo quadro: a altura só anda na primeira.
		var was := float(tall[0]) * u
		var dt := float(tall[1])
		var next := goal
		if was > 0.0 and dt > 0.0:
			var going := float(tall[3])
			var pull := (goal - was) * (1.0 - exp(-lerpf(SETTLE_LEG[0], SETTLE_LEG[1], going) * dt))
			if pull > 0.0:
				# Quem acabou de levar o golpe não sobe enquanto o joelho cede.
				pull *= 1.0 - maxf(felt, float(cap.get("struck", 0.0)))
			next = minf(was + clampf(pull, -SETTLE_LEG_MAX * u * dt, SETTLE_LEG_MAX * u * dt), maxf(goal, most))
			next = lerpf(goal, next, clampf(hold * lerpf(2.0, 1.3, going), 0.0, 1.0) * (1.0 - felt if goal < was else 1.0))
		tall[0] = next / u
		cap.rise = (next - goal) / u
		tall[2] = cap.rise
	return goal + float(cap.rise) * u


## Braço gravado, no comprimento deste atleta. `lead`: é a mão da frente.
static func arm(r: Rig2D, cap: Dictionary, lead: bool, shoulder: Vector3, u: float, post := Vector3.INF) -> Array:
	var pose: PackedVector3Array = cap.pose
	var south: bool = cap.south
	var style: Dictionary = cap.style
	var up := pose[L_UP if lead else R_UP]
	var fore := pose[L_FORE if lead else R_FORE]
	var a := r.upper_arm * r.reach_k * u
	var b := r.forearm * r.reach_k * u
	var upper := world(up, r.dir, south, float(cap.turn))
	var lower := world(fore, r.dir, south, float(cap.turn))
	var el := shoulder + upper * a
	var wr := el + lower * b
	var hands: Vector2 = cap.hands
	var own := hands.x if lead else hands.y
	var free := 1.0 - maxf(own, 0.6 * (hands.y if lead else hands.x))
	var off: Vector3 = style.lead if lead else style.rear
	# As gravações trazem a mão de trás baixa quando o parceiro é
	# menor. Aproximar a luva da bochecha conforme o próprio ombro.
	# A saída do golpe zera "free", preservando o alcance registrado.
	var lift := clampf((shoulder.y - wr.y) / u + (.09 if lead else .24), .0, .39)
	# Fora do alcance as mãos descem para a linha do peito e só sobem quando a distância fecha
	# (`RELAX`). Quem luta de guarda alta por escola ou por hábito solta bem menos.
	var loose := float(cap.get("slack", 0.0)) * clampf(1.0 - 1.7 * maxf(0.0, off.y), 0.45, 1.0) * (1.0 - r.guard_load) * float(r.capture_style.get("loose", 1.0))
	off.y -= (DROP.x if lead else DROP.y) * loose
	off.x += (0.10 if lead else 0.05) * loose
	lift *= 1.0 - 0.85 * loose
	off.y += lift * (.53 if lead else .86) * (1. - .48 * r.winded)
	off.y += deg_to_rad(float(r.manner.hands)) * 0.85 - 0.42 * r.winded * (0.6 if lead else 1.0) - 0.18 * r.guard_load
	off.z *= -1.0 if lead else 1.0
	if off.length_squared() * free > 0.0001:
		var goal := wr + world(off * u * free, r.dir, south, float(cap.turn))
		if post.is_finite():
			# Nas fotos de luta a mão de trás encosta na linha do queixo e a da frente fica solta, mas alta. Fora do alcance, cansado ou
			# com guarda baixa de hábito ela fica mais solta.
			var tight := free * (1.0 - 0.85 * loose) * (1.0 - 0.5 * r.winded) * clampf(1.0 + 0.03 * float(r.manner.hands), 0.45, 1.0)
			goal = goal.lerp(post, (0.55 if lead else 0.80) * clampf(tight, 0.0, 1.0))
		var line := goal - shoulder
		# Mão de guarda não estica até o fim nem passa da cabeça de quem está na frente.
		var span := minf((a + b) * lerpf(0.995, 0.80, free), lerpf(maxf(1.15 * u, minf(float(cap.get("gap", INF)), 9.0 * u) - 0.75 * u), 9.0 * u, own))
		var dist := clampf(line.length(), absf(a - b) + 0.05 * u, span)
		var d := line.normalized()
		var k := (a * a - b * b + dist * dist) / (2.0 * dist)
		var pole := (el - shoulder) - d * d.dot(el - shoulder)
		if pole.length_squared() < 0.0001:
			pole = Vector3.DOWN - d * d.dot(Vector3.DOWN)
		if post.is_finite() and not r.boxing:
			# Cotovelo fechado: aponta para a costela, e não para fora nem para a câmera. Com a mão baixa ele fica para trás, junto do
			# corpo: só com o "para baixo" o braço pendurado não tinha para onde dobrar, e o cotovelo subia acima do ombro.
			var rest := Vector3.DOWN + world(Vector3.LEFT, r.dir, south, float(cap.turn)) * lerpf(0.15, 0.95, loose)
			var tuck := rest - d * d.dot(rest)
			if tuck.length_squared() > 0.01:
				pole = _toward(pole.normalized(), tuck.normalized(), lerpf(0.35 if lead else 0.55, 0.85, loose) * clampf(free, 0.0, 1.0))
		el = shoulder + d * k + pole.normalized() * sqrt(maxf(0.0, a * a - k * k))
		wr = shoulder + d * dist
	return [el, wr]
