class_name Condicao
extends RefCounted
## O que o dia fez com o corpo: a lesão com que o atleta compete e o peso do momento. Entra depois do jeito (`Manner`), na corrida,
## na caminhada e na espera; gesto técnico com hora e lugar não muda.
##
## Lesão: vem de `info["cond"]` (`lesao` 0 a 1, `lesao_onde`). Quem poupa uma perna pisa nela por menos tempo, dobra menos, joga o
## tronco para cima dela no apoio e cai com o peso na boa. Ombro, punho e costas mexem no braço e no tronco.
## Pressão: `momento()` diz a fase e o quanto o instante decide; experiência, confiança e traço dizem o que isso faz. Um encolhe os
## ombros, respira curto e olha para os lados; outro abre o peito.

const Bn := preload("res://scripts/athlete/bones.gd")
const PERNA := ["coxa", "joelho", "tornozelo", "panturrilha"]
## Quanto o traço puxa para o nervoso (+) ou para quem cresce na hora grande (-).
const TRACO := {"timido": 0.75, "emotivo": 0.45, "brincalhao": 0.05, "explosivo": 0.0, "focado": -0.20, "calmo": -0.25, "frio": -0.55, "showman": -0.70}

static var _fase := 0.0
static var _decisivo := 0.0

var parte := ""
var lado := 0                      # 0 esquerda, 1 direita
var k := 0.0                       # tamanho da lesão no corpo
var genio := 0.0                   # -1 cresce na pressão, +1 sente
var firme := 0.0                   # experiência: segura a pressão
var pressao := -1.0                # posta de fora (0 a 1); -1 usa o momento da prova
var ritmo := 1.0                   # velocidade do ciclo agora: pisa rápido no lado ruim e demora no bom
var _lido := false
var _apoio := Vector2(0.5, 0.5)    # peso em cada perna, alisado
var _p := 0.0
var _t := 0.0
var _w := 0.0


## O esporte conta a fase (0 a 1) e o quanto o instante decide (0 a 1).
static func momento(fase: float, decisivo: float) -> void:
	_fase = fase
	_decisivo = decisivo


func le(info: Dictionary) -> void:
	_lido = true
	var c: Dictionary = info.get("cond", {})
	var sem := int(info.get("visual", info.get("semente", 7)))
	parte = str(c.get("lesao_onde", ""))
	k = smoothstep(0.05, 0.75, float(c.get("lesao", 0.0))) if parte != "" else 0.0
	lado = (sem / 5) % 2
	_t = float(sem % 97)
	firme = float(c.get("experiencia", 0.5))
	genio = clampf(float(TRACO.get(str(info.get("traco", "calmo")), 0.0)) + 0.9 * (0.55 - float(c.get("confianca", 0.55))) + 0.35 * (0.5 - firme), -1.0, 1.0)


## A perna boa, para a espera pôr o peso nela: 0 esquerda, 1 direita, -1 tanto faz.
func perna_boa() -> int:
	return 1 - lado if k > 0.12 and parte in PERNA else -1


static func _gira(p: Pose, b: int, eixo: Vector3, a: float) -> void:
	p.q[b] = p.q[b] * Quaternion(eixo, a)


func passo(a: Athlete, dt: float, on: bool, run: float) -> void:
	if not _lido and not a.info.is_empty():
		le(a.info)
		a.cansaco = maxf(a.cansaco, 0.55 * float((a.info.get("cond", {}) as Dictionary).get("fadiga", 0.0)))      # já chegou gasto
	ritmo = 1.0
	_w = move_toward(_w, 1.0 if on else 0.0, dt * 3.5)
	var alvo := pressao if pressao >= 0.0 else clampf(_fase * (0.35 + 0.65 * _decisivo) * (1.15 - 0.45 * firme), 0.0, 1.0)
	_p = move_toward(_p, alvo, dt * 0.6)
	if _w <= 0.0 or a.mode == 4 or not a._rise.is_empty() or not _lido:
		return
	_t += dt
	var w := smoothstep(0.0, 1.0, _w)
	var anda := smoothstep(0.4, 1.2, run)
	if k > 0.01:
		_poupa(a, dt, k * w, anda, run)
	if _p > 0.02 and absf(genio) > 0.03:
		_sente(a, _p * w, anda)


func _poupa(a: Athlete, dt: float, f: float, anda: float, run: float) -> void:
	var p := a.pose
	var ruim := 1.0 if lado == 0 else -1.0             # esquerda +X
	if parte in PERNA:
		for s in 2:
			_apoio[s] = lerpf(_apoio[s], 1.0 if a._lk_on[s] else 0.0, 1.0 - exp(-dt * 16.0))
		if anda <= 0.0:
			return
		var g := f * anda
		var no_ruim := _apoio[lado] * (1.0 - 0.6 * _apoio[1 - lado])
		var no_bom := _apoio[1 - lado] * (1.0 - 0.6 * _apoio[lado])
		ritmo = 1.0 + 0.36 * g * (no_ruim - no_bom)
		# o tronco passa por cima da perna ruim enquanto ela sustenta, e o corpo desce sobre a boa
		var tomba := deg_to_rad(11.0) * g * (no_ruim - 0.25 * no_bom)
		_gira(p, Bn.COLUNA, Vector3.BACK, -ruim * tomba * 0.6)
		_gira(p, Bn.PEITO, Vector3.BACK, -ruim * tomba * 0.4)
		_gira(p, Bn.PESCOCO, Vector3.BACK, ruim * tomba * 0.7)
		_gira(p, Bn.COLUNA, Vector3.RIGHT, deg_to_rad(5.5) * g)
		p.hip.y -= (0.046 * no_bom - 0.004 * no_ruim) * g
		p.hip.x += ruim * 0.016 * g * no_ruim / maxf(a.hip_h, 0.5)
		# no ar a perna ruim vai menos longe; cada lesão tira um pedaço diferente do movimento
		var ar := g * (1.0 - _apoio[lado])
		var cx := Bn.COXA_E if lado == 0 else Bn.COXA_D
		var c: Array = {"coxa": [0.48, 0.38, 0.0], "joelho": [0.20, 0.62, 0.0], "tornozelo": [0.24, 0.10, 0.80], "panturrilha": [0.30, 0.16, 0.65]}[parte]
		p.q[cx] = p.q[cx].slerp(Quaternion.IDENTITY, float(c[0]) * ar)
		p.q[cx + 1] = p.q[cx + 1].slerp(Quaternion.IDENTITY, float(c[1]) * ar)
		p.q[cx + 2] = p.q[cx + 2].slerp(Quaternion.IDENTITY, float(c[2]) * g)
		# o braço do lado ruim fica curto e o outro compensa
		for s in 2:
			var b := Bn.BRACO_E if s == 0 else Bn.BRACO_D
			if not a.held[s]:
				p.q[b] = Quaternion.IDENTITY.slerp(p.q[b], 1.0 + (0.16 if s != lado else -0.20) * g * smoothstep(1.0, 3.0, run))
		return
	if parte == "costas":
		# tronco em bloco: gira pouco, anda ereto e o pescoço faz o trabalho
		p.q[Bn.PEITO] = p.q[Bn.PEITO].slerp(Quaternion.IDENTITY, 0.55 * f)
		_gira(p, Bn.COLUNA, Vector3.RIGHT, deg_to_rad(-3.5) * f)
		_gira(p, Bn.COLUNA, Vector3.BACK, -ruim * deg_to_rad(2.5) * f)
		_gira(p, Bn.PESCOCO, Vector3.RIGHT, deg_to_rad(2.5) * f)
		return
	# ombro e punho: o braço anda colado, dobrado e quase parado
	if a.held[lado] or a.ik.has("mao_e" if lado == 0 else "mao_d"):
		return
	var o := Bn.OMBRO_E if lado == 0 else Bn.OMBRO_D
	var m := f if parte == "ombro" else 0.45 * f
	var colado := Quaternion(Vector3.BACK, ruim * deg_to_rad(3.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-8.0))
	var dobra := Quaternion(Vector3.BACK, -ruim * deg_to_rad(22.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(-lerpf(34.0, 78.0, anda)))
	p.q[o] = p.q[o] * Quaternion(Vector3.BACK, ruim * deg_to_rad(5.0) * m)
	p.q[o + 1] = p.q[o + 1].slerp(colado, 0.62 * m)
	p.q[o + 2] = p.q[o + 2].slerp(dobra, 0.55 * m)
	_gira(p, Bn.PEITO, Vector3.BACK, -ruim * deg_to_rad(3.5) * m)


func _sente(a: Athlete, f: float, anda: float) -> void:
	var p := a.pose
	var n := f * maxf(genio, 0.0)
	var c := f * maxf(-genio, 0.0)
	var parado := 1.0 - anda
	# respiração curta e alta de quem está nervoso, por cima da respiração do jeito
	var ar := sin(_t * TAU * 0.62) * n * parado
	var ombro := deg_to_rad(13.0) * n - deg_to_rad(2.5) * c + deg_to_rad(2.2) * ar
	p.q[Bn.OMBRO_E] = p.q[Bn.OMBRO_E] * Quaternion(Vector3.BACK, ombro)
	p.q[Bn.OMBRO_D] = p.q[Bn.OMBRO_D] * Quaternion(Vector3.BACK, -ombro)
	_gira(p, Bn.PEITO, Vector3.RIGHT, deg_to_rad(8.0) * n - deg_to_rad(9.0) * c - deg_to_rad(1.8) * ar)
	_gira(p, Bn.PESCOCO, Vector3.RIGHT, deg_to_rad(9.0) * n + deg_to_rad(3.0) * c)
	_gira(p, Bn.CABECA, Vector3.RIGHT, deg_to_rad(-3.0) * n - deg_to_rad(4.0) * c)
	# olhares rápidos para os lados: a cabeça vai, segura e volta, sem ritmo certo
	var vez := floorf(_t / 1.7)
	var sorte := fposmod(sin(vez * 12.9898) * 43758.5453, 1.0)
	var u := _t / 1.7 - vez
	var vai := smoothstep(0.0, 0.14, u) * (1.0 - smoothstep(0.55, 0.72, u)) if sorte > 0.45 else 0.0
	_gira(p, Bn.PESCOCO, Vector3.UP, deg_to_rad(24.0) * n * parado * vai * (1.0 if sorte > 0.72 else -1.0))
	for s in 2:
		if a.held[s] or a.ik.has("mao_e" if s == 0 else "mao_d"):
			continue
		var sg := 1.0 if s == 0 else -1.0
		var b := Bn.BRACO_E if s == 0 else Bn.BRACO_D
		# nervoso: braço junto do corpo, cotovelo dobrado, mão que não para. Confiante: braço solto e aberto
		p.q[b] = Quaternion(Vector3.BACK, sg * (deg_to_rad(9.0) * c - deg_to_rad(2.0) * n)) * p.q[b]
		if parado > 0.0 and n > 0.0:
			# as mãos sobem à frente da barriga e uma esfrega a outra; de tempos em tempos descem
			var junta := n * parado * smoothstep(-0.35, 0.25, sin(_t * 0.43))
			p.q[b] = Quaternion(Vector3.RIGHT, -deg_to_rad(14.0) * junta) * p.q[b]
			p.q[b + 1] = Quaternion(Vector3.BACK, -sg * deg_to_rad(54.0) * junta) * Quaternion(Vector3.RIGHT, -deg_to_rad(64.0 + 6.0 * sin(_t * 5.1 + s * PI)) * junta) * p.q[b + 1]
		_gira(p, b + 2, Vector3.BACK, sg * deg_to_rad(7.0) * n * parado * sin(_t * (8.3 + 1.1 * s) + s * 2.0) * smoothstep(0.35, 0.9, sin(_t * 0.9 + s)))
