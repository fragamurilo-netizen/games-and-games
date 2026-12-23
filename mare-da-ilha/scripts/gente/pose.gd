class_name Pose
extends RefCounted
## Alvo do corpo em pontos (metros, no espaço do nó do surfista: X = esquerda da prancha, Y = cima,
## Z = bico). Quem anima escreve aqui; o Corpo resolve braços e pernas por cinemática inversa.
## Índice 0 = lado esquerdo do corpo, 1 = direito.

var quadril := Vector3(0, 0.9, 0)
var q := Quaternion.IDENTITY              # giro do quadril
var coluna := Quaternion.IDENTITY         # dobra da lombar (relativa)
var peito := Quaternion.IDENTITY          # dobra do peito (relativa)
var olhar := Vector3(0, 0, 1)             # para onde o rosto aponta
var cima := Vector3.UP                    # para onde fica o alto da cabeça
var pe := [Vector3(0.1, 0.08, 0), Vector3(-0.1, 0.08, 0)]          # tornozelos
var q_pe := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var joelho := [Vector3(0, 0, 1), Vector3(0, 0, 1)]                 # para onde o joelho aponta
var mao := [Vector3(0.25, 0.85, 0.05), Vector3(-0.25, 0.85, 0.05)] # punhos
var q_mao := [Quaternion.IDENTITY, Quaternion.IDENTITY]
var w_mao := [0.0, 0.0]                   # 0 = mão segue o antebraço, 1 = usa q_mao
var cotovelo := [Vector3(0.3, -0.2, -1), Vector3(-0.3, -0.2, -1)]  # para onde o cotovelo aponta
var dedos := [0.25, 0.25]                 # 0 aberta .. 1 punho
var boca := 0.0
var olhos := 0.0                          # 0 aberto .. 1 fechado
var sorriso := 0.0


## Aproxima esta pose de `b`. Cada parte tem o seu passo (0..1): mãos chegam depois do quadril.
func rumo(b: Pose, k_corpo: float, k_mao: float, k_pe: float) -> void:
	quadril = quadril.lerp(b.quadril, k_corpo)
	q = q.slerp(b.q, k_corpo).normalized()
	coluna = coluna.slerp(b.coluna, k_corpo).normalized()
	peito = peito.slerp(b.peito, k_corpo).normalized()
	olhar = _dir(olhar, b.olhar, minf(k_corpo * 1.3, 1.0))
	cima = _dir(cima, b.cima, k_corpo)
	boca = lerpf(boca, b.boca, k_corpo)
	olhos = lerpf(olhos, b.olhos, minf(k_corpo * 2.0, 1.0))
	sorriso = lerpf(sorriso, b.sorriso, k_corpo * 0.5)
	for i in 2:
		pe[i] = (pe[i] as Vector3).lerp(b.pe[i], k_pe)
		q_pe[i] = (q_pe[i] as Quaternion).slerp(b.q_pe[i], k_pe).normalized()
		joelho[i] = _dir(joelho[i], b.joelho[i], k_corpo)
		mao[i] = (mao[i] as Vector3).lerp(b.mao[i], k_mao)
		q_mao[i] = (q_mao[i] as Quaternion).slerp(b.q_mao[i], k_mao).normalized()
		w_mao[i] = lerpf(w_mao[i], b.w_mao[i], k_mao)
		cotovelo[i] = _dir(cotovelo[i], b.cotovelo[i], k_mao)
		dedos[i] = lerpf(dedos[i], b.dedos[i], k_mao)


## Como rumo(), mas o quadril e as mãos têm massa: chegam com velocidade, passam um pouco e voltam.
## `wc`, `wm`, `wp` são frequências (rad/s) do corpo, das mãos e dos pés.
var v_quadril := Vector3.ZERO
var v_mao := [Vector3.ZERO, Vector3.ZERO]

func mola(b: Pose, dt: float, wc: float, wm: float, wp: float) -> void:
	var q0 := quadril
	var m0 := [mao[0], mao[1]]
	rumo(b, 1.0 - exp(-dt * wc), 1.0 - exp(-dt * wm), 1.0 - exp(-dt * wp))
	quadril = q0
	mao = m0
	var resta := dt
	while resta > 1e-5:                     # passo curto: não explode com o jogo lento
		var h := minf(resta, 1.0 / 120.0)
		resta -= h
		var w := wc * 1.5
		v_quadril += ((b.quadril - quadril) * w * w - v_quadril * 2.0 * 0.80 * w) * h
		quadril += v_quadril * h
		var wj := wm * 1.7
		for i in 2:
			v_mao[i] += (((b.mao[i] as Vector3) - mao[i]) * wj * wj - (v_mao[i] as Vector3) * 2.0 * 0.62 * wj) * h
			mao[i] += v_mao[i] * h


func parar() -> void:
	v_quadril = Vector3.ZERO
	v_mao = [Vector3.ZERO, Vector3.ZERO]


## Mistura com `b`: k = 0 fica esta, k = 1 vira `b` (tudo por igual).
func misturar(b: Pose, k: float) -> void:
	rumo(b, k, k, k)


static func _dir(a: Vector3, b: Vector3, k: float) -> Vector3:
	var r := a.normalized().lerp(b.normalized(), k)
	return r.normalized() if r.length_squared() > 1e-5 else b.normalized()
