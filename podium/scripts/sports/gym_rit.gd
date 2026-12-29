class_name GymRit
extends GymPerf
## Ginástica rítmica com arco, bola e maças. Cada manejo é uma física própria, comandada direto pela jogadora:
##
## rolo    o aparelho rola de uma mão à outra pelos braços e pelo peito: o declive dos braços dá a velocidade, a lateral
##         é equilíbrio (o arco se firma com a velocidade, a bola não); chegar rápido demais o joga longe.
## palma   a bola solta na palma aberta: cada balanço do corpo a empurra, e as setas inclinam a mão. Agarrar salva e desconta.
## quica   a bola cai e volta de verdade; a palma empurra no alto do quique, e segurar manda mais fundo para um quique alto.
## corda   o arco gira como corda de pular: o salto precisa estar no ar quando o aro passa pelos pés.
## gira    o arco gira na mão durante o pivô: empurrar na hora do balanço dá velocidade, fora dela freia.
## moinho  duas maças em círculos opostos: cada mão empurra a sua quando ela passa embaixo, sem perder a alternância.
## malab   malabares: cada maça volta à mão dela pelo tempo de voo que o próprio lançamento deu.
## lanc    lançamento: a força decide o tempo de voo e o erro decide onde cai; a ginasta corre para baixo e pega na hora.
##
## Notas: D, arte e execução separadas (painéis de quatro, caem a maior e a menor). Perda do aparelho: 0,5 parada, 0,7 em até
## três passos, 1,0 mais longe. Série curta: um elemento por grupo, o resto entra na nota de partida.

const Bn := preload("res://scripts/athlete/bones.gd")
const RA := 0.42                   # raio do arco (84 cm)
const RB := 0.095                  # raio da bola (19 cm)
const FY := 0.108
const LISTAS := {
	"arco": [
		["Rolamento no corpo", "rolo", [
			["Rolamento de mão a mão", 0.2, 1.2, {"vz": 1}],
			["Rolamento de ida e volta", 0.4, 1.0, {"vz": 2}],
			["Três rolamentos seguidos", 0.6, 0.82, {"vz": 3}]]],
		["Salto", "corda", [
			["Dois saltos por dentro do arco", 0.2, 1.2, {"vz": 2, "lo": 0.85, "hi": 1.35}],
			["Três jetés por dentro do arco", 0.4, 1.0, {"vz": 3, "lo": 1.05, "hi": 1.45}],
			["Cinco saltos com o arco rápido", 0.6, 0.84, {"vz": 5, "lo": 1.3, "hi": 1.62}]]],
		["Giro", "gira", [
			["Pivô com o arco na mão", 0.2, 1.2, {"T": 4.0, "lo": 1.1, "hi": 2.2, "v": 1}],
			["Pivô duplo com o arco no alto", 0.4, 1.0, {"T": 4.4, "lo": 1.45, "hi": 2.2, "v": 2}],
			["Pivô triplo com o arco rápido", 0.6, 0.82, {"T": 4.8, "lo": 1.75, "hi": 2.25, "v": 3}]]],
		["Lançamento", "lanc", [
			["Lançamento com giro", 0.3, 1.2, {"tz": 0.5, "Tf": 1.35, "rol": 0}],
			["Lançamento com rolamento", 0.5, 1.0, {"tz": 0.7, "Tf": 1.85, "rol": 1}],
			["Lançamento alto com dois rolamentos", 0.8, 0.8, {"tz": 0.88, "Tf": 2.35, "rol": 2}]]],
		["Final", "lanc", [
			["Arco que rola e volta", 0.2, 1.2, {"tz": 0.45, "Tf": 1.7, "rol": 0, "chao": 1}],
			["Arco que volta com estrela", 0.3, 1.0, {"tz": 0.6, "Tf": 2.1, "rol": 0, "chao": 1, "c": "estrela"}],
			["Arco que volta com rolamento", 0.5, 0.82, {"tz": 0.78, "Tf": 2.5, "rol": 1, "chao": 1}]]],
	],
	"bola": [
		["Equilíbrio", "palma", [
			["Bola na palma em arabesque", 0.2, 1.2, {"T": 3.8, "vz": 2, "c": "arab"}],
			["Pivô com a bola na palma", 0.4, 1.0, {"T": 4.4, "vz": 3, "c": "pivo", "v": 1}],
			["Pivô duplo com a bola no alto", 0.6, 0.82, {"T": 5.0, "vz": 4, "c": "pivo", "v": 2}]]],
		["Quiques", "quica", [
			["Série de quiques", 0.2, 1.2, {"qs": [0, 0, 0, 0]}],
			["Quiques com um alto", 0.4, 1.0, {"qs": [0, 0, 1, 0]}],
			["Dois quiques altos com giro", 0.6, 0.84, {"qs": [0, 1, 0, 1, 0]}]]],
		["Rolamento", "rolo", [
			["Rolamento de mão a mão", 0.2, 1.2, {"vz": 1}],
			["Rolamento de ida e volta", 0.4, 1.0, {"vz": 2}],
			["Três rolamentos seguidos", 0.6, 0.82, {"vz": 3}]]],
		["Lançamento", "lanc", [
			["Lançamento com giro", 0.3, 1.2, {"tz": 0.5, "Tf": 1.3, "rol": 0}],
			["Lançamento com rolamento", 0.5, 1.0, {"tz": 0.7, "Tf": 1.8, "rol": 1}],
			["Lançamento alto com dois rolamentos", 0.8, 0.8, {"tz": 0.88, "Tf": 2.3, "rol": 2}]]],
		["Final", "palma", [
			["Onda do corpo com a bola", 0.1, 1.2, {"T": 3.0, "vz": 1, "c": "onda"}],
			["Onda com a bola nas pontas dos dedos", 0.3, 1.0, {"T": 3.6, "vz": 2, "c": "onda"}],
			["Penché com a bola na palma", 0.5, 0.8, {"T": 4.2, "vz": 3, "c": "arab3"}]]],
	],
	"macas": [
		["Moinhos", "moinho", [
			["Moinhos em pé", 0.2, 1.2, {"T": 3.6, "lo": 0.95, "hi": 1.7, "c": "pe"}],
			["Moinhos no pivô", 0.4, 1.0, {"T": 4.2, "lo": 1.15, "hi": 1.75, "c": "pivo", "v": 1}],
			["Moinhos rápidos no pivô duplo", 0.6, 0.82, {"T": 4.8, "lo": 1.4, "hi": 1.85, "c": "pivo", "v": 2}]]],
		["Malabares", "malab", [
			["Malabares baixos", 0.2, 1.2, {"vz": 5, "Te": 0.92, "Td": 0.92}],
			["Malabares longos", 0.4, 1.0, {"vz": 7, "Te": 0.86, "Td": 0.86}],
			["Malabares rápidos", 0.6, 0.84, {"vz": 9, "Te": 0.74, "Td": 0.74}]]],
		["Assimétrico", "malab", [
			["Uma alta e uma baixa", 0.2, 1.15, {"vz": 5, "Te": 1.2, "Td": 0.8}],
			["Dois tempos contra um", 0.3, 0.98, {"vz": 6, "Te": 1.3, "Td": 0.65}],
			["Três tempos contra dois", 0.5, 0.82, {"vz": 8, "Te": 1.14, "Td": 0.76}]]],
		["Lançamento", "lanc", [
			["Duas maças com giro", 0.3, 1.2, {"tz": 0.5, "Tf": 1.35, "rol": 0, "duas": 1}],
			["Duas maças com rolamento", 0.5, 1.0, {"tz": 0.7, "Tf": 1.8, "rol": 1, "duas": 1}],
			["Duas maças com dois rolamentos", 0.8, 0.8, {"tz": 0.88, "Tf": 2.3, "rol": 2, "duas": 1}]]],
		["Final", "moinho", [
			["Moinhos curtos", 0.1, 1.2, {"T": 2.8, "lo": 0.95, "hi": 1.7, "c": "pe"}],
			["Moinhos em arabesque", 0.3, 1.0, {"T": 3.4, "lo": 1.15, "hi": 1.75, "c": "arab"}],
			["Moinhos rápidos em penché", 0.5, 0.82, {"T": 4.0, "lo": 1.4, "hi": 1.85, "c": "arab3"}]]],
	],
}
const VIDEAL := 0.95               # velocidade boa do rolamento pelo corpo (m/s)
const LB := 1.55                   # de palma a palma, pelo peito
const TJ := 0.47                   # tempo no ar do salto por dentro do arco
const HM := 1.02                   # altura da palma que quica

var fq := 0.0                      # qualidade acumulada do manejo
var fn := 0.0
var sx := 0.0                      # rolamento: caminho de 0 a 1
var vx := 0.0
var ly := 0.0                      # lateral, 1 = cai
var lv := 0.0
var incl := 0.0
var volta := 0
var bp := Vector2.ZERO             # bola na palma, 1 = borda
var bv := Vector2.ZERO
var emp: Array = []                # empurrões do corpo: [instante, direção]
var gt := 9.0
var ra := [0.0, 0.5]               # rotores (voltas)
var rw := [0.0, 0.0]               # voltas por segundo
var alt_t := 0.0
var jt := -1.0                     # tempo no ar do salto (-1 = no chão)
var bate := 0
var mal: Array = []                # malabares: [{t, T, n}]
var bz := 1.0                      # bola que quica: altura e velocidade
var bvz := 0.0
var qk := 0
var seg_t := -1.0                  # quanto a palma segura o quique alto
var alto := false
var off := Vector2.ZERO            # onde o aparelho cai, em metros, a partir da mão
var off0 := Vector2.ZERO
var andou := 0.0
var pegas := 0
var pd := 0.0                      # distância da perda
var aviso := ""
var aviso_t := 9.0


static func lista(k: String) -> Array:
	return LISTAS[k]


func _comeca() -> void:
	pos = Vector2(-3.0, -3.0)
	dirv = Vector2(0.7071, 0.7071)


func _diz(t: String) -> void:
	aviso = t
	aviso_t = 0.0


func _mede(q: float, dt: float) -> void:
	fq += clampf(q, 0.0, 1.0) * dt
	fn += dt


func _run(dt: float) -> void:
	aviso_t += dt
	match st:
		"ini":
			if tt >= 1.5:
				_next()
		"prep":
			if tt >= 0.7:
				_abre()
		"faz":
			match str(e["t"]):
				"rolo":
					_rolo(dt)
				"palma":
					_palma(dt)
				"quica":
					_quica(dt)
				"corda":
					_corda(dt)
				"gira":
					_gira(dt)
				"moinho":
					_moinho(dt)
				"malab":
					_malab(dt)
		"carga":
			_carga(dt)
		"voa":
			_voa(dt)
		"perde":
			if tt >= 1.5 + 0.55 * pd:
				_ev("recupera")
				_go("pos")
		"pos":
			if tt >= 0.45:
				_next()
		"fim":
			if tt >= 1.8:
				done = true


func _abre() -> void:
	fq = 0.0
	fn = 0.0
	var wf := float(e["wf"])
	match str(e["t"]):
		"lanc":
			charge = 0.0
			charged = false
			_go("carga")
			return
		"rolo":
			sx = 0.0
			vx = 0.85
			ly = rng.randfn(0.0, 0.10)
			lv = 0.0
			incl = 0.0
			volta = 0
		"palma":
			bp = Vector2.ZERO
			bv = Vector2.ZERO
			gt = 9.0
			emp = []
			var n := int(e["vz"])
			for j in n:
				emp.append([float(e["T"]) * (j + 0.7) / (n + 0.6), Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 2.3) * (2.05 - 1.0 * wf)])
		"quica":
			bz = HM
			bvz = 0.0
			qk = 0
			seg_t = -1.0
			alto = false
		"corda":
			ra[0] = 0.18
			rw[0] = float(e["lo"]) + 0.08
			jt = -1.0
			volta = 0
			bate = 0
		"gira":
			ra[0] = 0.4
			rw[0] = lerpf(float(e["lo"]), float(e["hi"]), 0.5)
			lean = 0.0
			leanv = rng.randfn(0.0, 0.2)
		"moinho":
			ra = [0.25, 0.75]
			rw = [lerpf(float(e["lo"]), float(e["hi"]), 0.5), lerpf(float(e["lo"]), float(e["hi"]), 0.5)]
			alt_t = 0.0
		"malab":
			mal = [{"t": 0.0, "T": float(e["Te"]), "k": 0}, {"t": -0.5 * minf(float(e["Te"]), float(e["Td"])), "T": float(e["Td"]), "k": 0}]
			volta = 0
	_ev("comeca", i)
	_go("faz")


## Fim do manejo com qualidade f (0 a 1): vale o elemento, a arte e o desconto técnico.
func _fecha(f: float) -> void:
	f = clampf(f, 0.0, 1.0)
	e["f"] = f
	e["ok"] = f >= 0.35
	art += 0.45 * (1.0 - f)
	if f < 0.78:
		_ded("Manejo impreciso" if f >= 0.35 else "Manejo falhou", 0.1 if f >= 0.6 else (0.3 if f >= 0.35 else 0.5))
	forma(f)
	_ev("fecha", f)
	_go("pos")


## Perda do aparelho, a d metros da ginasta.
func _perde(d: float) -> void:
	falls += 1
	pd = clampf(d, 0.2, 3.0)
	e["ok"] = false
	art += 0.3
	_ded("Perda do aparelho", 0.5 if d < 0.6 else (0.7 if d < 1.7 else 1.0))
	forma(0.0)
	_ev("perde", d)
	_go("perde")


# ------------------------------------------------------------------ manejos

func _rolo(dt: float) -> void:
	var bola := kind == "bola"
	incl = move_toward(incl, in_dir.x, dt * 5.5)
	# do ombro ao peito sobe, do peito ao ombro desce; o declive dos braços soma ou tira
	vx += ((1.75 if bola else 1.35) * incl - 0.62 * cos(PI * sx) - 0.12) * dt
	if vx < 0.10:
		vx = 0.55
		_ded("Aparelho parou no rolamento", 0.3)
		_diz("PAROU NO BRAÇO")
		fn += 0.5
		_ev("raspa", 0.0)
	sx += vx / LB * dt
	# lateral: o arco girando se firma sozinho, a bola depende da mão
	var solto := (3.6 if bola else 5.2 / (0.6 + 1.6 * vx * vx)) * (1.55 - 0.5 * float(e["wf"]))
	lv += (ly * solto + 0.75 * sin(T * 3.1 + i) * (2.0 - float(e["wf"])) + in_dir.y * 6.0) * dt
	lv *= 1.0 - 1.2 * dt
	ly += lv * dt
	_mede(1.0 - 0.75 * clampf(absf(vx - VIDEAL) / (0.6 * float(e["wf"])), 0.0, 1.0) - 0.45 * absf(ly), dt)
	if absf(ly) >= 1.0:
		_diz("CAIU DO BRAÇO")
		_perde(0.4 + 0.5 * vx)
		return
	if sx >= 1.0:
		if vx > 1.75:
			_diz("RÁPIDO DEMAIS: PASSOU DA MÃO")
			_perde(vx)
			return
		if vx > 1.35:
			_ded("Pegada brusca", 0.1)
		volta += 1
		_ev("nota", 1.0)
		if volta >= int(e["vz"]):
			_fecha(fq / maxf(fn, 0.1))
			return
		sx = 0.0
		vx = clampf(vx * 0.9, 0.6, 1.1)
		ly *= 0.5
		lv *= 0.3


func _palma(dt: float) -> void:
	gt += dt
	var wf := float(e["wf"])
	var bal := 0.0
	for p: Array in emp:
		var u := tt - float(p[0])
		if u > 0.0 and u < 0.4:
			bv += (p[1] as Vector2) * dt / 0.4
			bal = 1.0
	bv += (bp * (2.4 - 0.9 * wf) + in_dir.limit_length(1.0) * 4.6) * dt
	bv += Vector2(sin(T * 2.3 + i), cos(T * 1.7)) * 0.35 * (1.5 - 0.5 * wf) * dt
	bv *= 1.0 - 0.9 * dt
	bp += bv * dt
	if hit_a and gt > 0.6 and bp.length() > 0.35:
		gt = 0.0
		bp *= 0.12
		bv *= 0.1
		_ded("Bola agarrada", 0.1)
		_diz("AGARROU: -0,1")
		_ev("mao", 0.2)
	_mede(1.08 - 1.25 * bp.length(), dt)
	if bp.length() >= 1.0:
		_diz("A BOLA ESCAPOU DA PALMA")
		_perde(0.5 + bv.length() * 0.4)
		return
	if tt >= float(e["T"]):
		_ev("firme")
		_fecha(fq / maxf(fn, 0.1))


## Tempo até a bola estar no alto do quique, à altura da palma (negativo: já passou).
func falta_quique() -> float:
	if alto:
		# desce de um quique alto: a hora é quando cruza a altura da palma
		var a := 0.5 * 9.8
		var h := maxf(bz, HM)
		if bvz <= 0.0 and bz < HM:
			return -(HM - bz) / maxf(0.5, -bvz)
		return (bvz + sqrt(maxf(0.0, bvz * bvz + 4.0 * a * (h - HM)))) / (2.0 * a) if bz > HM or bvz > 0.0 else 0.0
	return bvz / 9.8 if bvz > -6.0 else 9.0


func _quica(dt: float) -> void:
	var qs: Array = e["qs"]
	var fundo := qk < qs.size() and int(qs[qk]) == 1
	if seg_t >= 0.0:
		# a palma acompanha a bola e carrega o quique alto
		seg_t += dt
		bz = HM - 0.12 * minf(seg_t / 0.5, 1.0)
		if not in_a or seg_t > 0.75:
			var er := absf(seg_t - 0.42)
			var q := clampf(1.0 - er / (0.30 * wk * float(e["wf"])), 0.0, 1.0)
			_mede(q, 1.0)
			_empurra(lerpf(1.45, 2.35, clampf(seg_t / 0.6, 0.0, 1.0)))
			alto = true
			seg_t = -1.0
			_diz("QUIQUE ALTO" if q > 0.5 else ("FRACO" if er > 0.0 and in_a == false else "PESADO"))
			_ev("lanca", q)
		return
	bvz -= 9.8 * dt
	bz += bvz * dt
	if bz <= RB:
		bz = RB
		if absf(bvz) < 1.6:
			_diz("A BOLA MORREU")
			_perde(0.5)
			return
		bvz = -bvz * 0.84
		gt = 0.0 if gt < 0.0 else gt
		_ev("quica")
		pumped = false
		empty += 1
		if empty >= 2:
			# dois quiques sem a palma: perdeu o contato
			_ded("Bola sem comando", 0.3)
			_diz("QUICOU SEM A PALMA")
			fn += 0.6
			empty = 0
			bvz = sqrt(2.0 * 9.8 * (HM - RB)) * 1.02
	if hit_a and not pumped and bvz < 2.6 and bz > 0.45:
		var ft := absf(falta_quique())
		var w := (0.24 if not alto else 0.17) * wk * float(e["wf"])
		if ft > w * 1.9:
			_diz("CEDO" if bvz > 0.0 else "TARDE")
			fn += 0.25
			return
		pumped = true
		empty = 0
		var q := clampf(1.0 - ft / w, 0.0, 1.0)
		_mede(0.25 + 0.75 * q if q > 0.0 else 0.0, 1.0)
		if q <= 0.0:
			_ded("Batida fora da palma", 0.1)
		_ev("nota", 1.0 if q > 0.4 else 0.0)
		alto = false
		if fundo:
			seg_t = 0.0
			bz = HM
			bvz = 0.0
			qk += 1
			return
		qk += 1
		if qk >= qs.size():
			_ev("pega")
			_fecha(fq / maxf(fn, 0.1))
			return
		# batida fora de hora devolve um quique mais baixo
		_empurra(HM * lerpf(0.86, 1.0, q))


## Empurra a bola para o chão com a força que a faz voltar até h.
func _empurra(h: float) -> void:
	var vf := sqrt(2.0 * 9.8 * maxf(0.2, h - RB)) / 0.84
	bvz = -sqrt(maxf(0.1, vf * vf - 2.0 * 9.8 * (bz - RB)))
	pumped = true


## Tempo até o aro passar pelos pés.
func falta_aro() -> float:
	return (1.0 - fposmod(ra[0], 1.0)) / maxf(rw[0], 0.2)


func _corda(dt: float) -> void:
	if jt >= 0.0:
		jt += dt
		if jt >= TJ:
			jt = -1.0
	elif hit_a:
		jt = 0.0
		_ev("impulso", 0.0)
	rw[0] = clampf(float(rw[0]) + (in_dir.y * 0.75 - 0.10) * dt, 0.5, 2.2)
	var antes := floorf(ra[0])
	ra[0] = float(ra[0]) + float(rw[0]) * dt
	var lo := float(e["lo"])
	var hi := float(e["hi"])
	var w := float(rw[0])
	_mede(1.0 - clampf(maxf(lo - w, w - hi) / 0.35, 0.0, 1.0), dt * 0.35)
	if floorf(ra[0]) > antes:
		# o aro passa pelos pés agora: quem está no meio do salto passa com folga
		var q := 0.0
		if jt >= 0.0:
			q = 1.0 - absf(jt - TJ * 0.5) / (TJ * 0.5)
		volta += 1
		if q > 0.14:
			_mede(minf(1.0, 0.35 + 0.9 * q), 0.6)
			_ev("nota", 1.0)
		else:
			bate += 1
			_ded("Pé no arco", 0.3)
			_diz("PÉ NO ARCO")
			_ev("raspa", 0.0)
			fn += 0.6
			rw[0] = w * 0.72
			if bate >= 2:
				_perde(0.7)
				return
		if volta >= int(e["vz"]):
			_ev("firme")
			_fecha(fq / maxf(fn, 0.1))


func _gira(dt: float) -> void:
	_balance(dt, 0.55 + 0.35 * int(e["v"]))
	if absf(lean) >= 1.0:
		lean = signf(lean) * 0.3
		leanv = 0.0
		fn += 0.6
		_ded("Desequilíbrio no giro", 0.3)
	var w := float(rw[0])
	w -= (0.20 + 0.16 * w) * dt
	ra[0] = float(ra[0]) + w * dt
	var d := wrapf(float(ra[0]), -0.5, 0.5)
	if hit_a:
		var q := 1.0 - absf(d) / (0.24 * wk * float(e["wf"]))
		w += 0.40 * q if q > 0.0 else -0.28
		_ev("nota", 1.0 if q > 0.0 else 0.0)
		pump_q = clampf(q, 0.0, 1.0)
		if q <= 0.0:
			_diz("CONTRA O GIRO")
	var lo := float(e["lo"])
	var hi := float(e["hi"])
	if w > hi * 1.28:
		_diz("RÁPIDO DEMAIS: SAIU DA MÃO")
		rw[0] = w
		_perde(1.4)
		return
	if w < 0.55:
		w = 1.0
		fn += 0.5
		_ded("O arco parou", 0.3)
		_diz("O ARCO PAROU")
	rw[0] = w
	_mede(1.0 - clampf(maxf(lo - w, w - hi) / 0.35, 0.0, 1.0) - 0.4 * absf(lean), dt)
	if tt >= float(e["T"]):
		_ev("firme")
		_fecha(fq / maxf(fn, 0.1))


## Quanto falta para os moinhos ficarem alternados (voltas, 0 = opostos).
func desencontro() -> float:
	return wrapf(float(ra[0]) - float(ra[1]) - 0.5, -0.5, 0.5)


func _moinho(dt: float) -> void:
	var lo := float(e["lo"])
	var hi := float(e["hi"])
	var fora := 0.0
	for k in 2:
		var w := float(rw[k])
		w -= (0.12 + 0.24 * w * w * 0.5) * dt
		ra[k] = float(ra[k]) + w * dt
		if hits.has("left" if k == 0 else "right"):
			var d := wrapf(float(ra[k]), -0.5, 0.5)
			var q := 1.0 - absf(d) / (0.26 * wk * float(e["wf"]))
			if d > 0.38 or d < -0.38:
				pass
			elif q > 0.0:
				# a palma leva a maça à velocidade da mão; empurrar cedo adianta o círculo, tarde atrasa
				w = lerpf(w, hi - 0.06, 0.35 + 0.35 * q)
				ra[k] = float(ra[k]) - d * 0.75
				_ev("nota", 1.0)
			else:
				w -= 0.16
				_ev("nota", 0.0)
		if w < 0.5:
			w = 0.85
			fn += 0.4
			_ded("Maça parou", 0.1)
			_diz("A MAÇA PAROU")
		rw[k] = w
		fora = maxf(fora, maxf(lo - w, w - hi))
	var dif := absf(desencontro())
	if dif > 0.24:
		alt_t += dt
		if alt_t > 0.7:
			alt_t = -0.8
			_ded("Moinho sem alternância", 0.1)
			_diz("AS MAÇAS SE ENCONTRARAM")
			_ev("raspa", 0.0)
	else:
		alt_t = 0.0
	_mede(1.08 - 0.7 * clampf(dif / 0.28, 0.0, 1.0) - 0.6 * clampf(fora / 0.4, 0.0, 1.0), dt)
	if tt >= float(e["T"]):
		_ev("firme")
		_fecha(fq / maxf(fn, 0.1))


func janela_malab() -> float:
	return 0.20 * wk * float(e["wf"])


func _malab(dt: float) -> void:
	var w := janela_malab()
	for k in 2:
		var m: Dictionary = mal[k]
		m["t"] = float(m["t"]) + dt
		if float(m["t"]) < 0.0:
			continue
		var er := float(m["t"]) - float(m["T"])
		if hits.has("left" if k == 0 else "right"):
			if er < -w * 1.6:
				# a mão subiu sem maça: perde o tempo do corpo
				fn += 0.12
				_ev("nota", 0.0)
				continue
			var q := clampf(1.0 - absf(er) / w, 0.0, 1.0)
			_mede(0.3 + 0.7 * q if q > 0.0 else 0.0, 1.0)
			if q <= 0.0:
				_ded("Pegada imprecisa", 0.1)
			_ev("nota", 1.0 if q > 0.35 else 0.0)
			volta += 1
			if volta >= int(e["vz"]):
				_ev("pega")
				_fecha(fq / maxf(fn, 0.1))
				return
			# pegou cedo, a mão estava alta e joga mais alto; tarde, joga baixo e volta depressa
			m["T"] = float(e["Te" if k == 0 else "Td"]) * clampf(1.0 - 0.55 * er / maxf(0.2, float(m["T"])), 0.8, 1.18)
			m["t"] = 0.0
			m["k"] = int(m["k"]) + 1
		elif er > w:
			_diz("A MAÇA CAIU")
			e["mao_p"] = k
			_perde(0.5 + 0.5 * rng.randf())
			return


func _carga(dt: float) -> void:
	if in_a:
		charged = true
		charge = minf(charge + dt / 1.1, 1.25)
	if not ((charged and not in_a) or charge >= 1.25 or (not charged and tt > 2.6)):
		return
	if not charged:
		_ded("Lançamento não executado", 0.5)
		forma(0.0)
		_go("pos")
		return
	var wf := float(e["wf"])
	var er := charge - float(e["tz"])
	e["cer"] = er
	var ae := absf(er)
	var zw := 0.09 * margin(0) * wf
	if ae > zw:
		_ded("Lançamento fora do eixo", 0.1 if ae < zw + 0.1 else 0.3)
	# força a mais cai longe, a menos cai curto; o eixo treme com quem lança
	off0 = Vector2(rng.randfn(0.0, 0.22 + 0.55 * (1.0 - minf(1.0, hab("aparelho")))) * (1.6 - 0.5 * wf), er * 3.2 + rng.randfn(0.0, 0.18))
	if e.has("chao"):
		off0 = Vector2(off0.x * 1.5, 0.0)
	off0 = off0.limit_length(1.9)
	off = off0
	andou = 0.0
	pegas = 0
	fl_t = 0.0
	fl_ok = 0
	e["Tr"] = float(e["Tf"]) * clampf(1.0 + 0.55 * er, 0.8, 1.2)
	cw = 0.15 * margin(3) * wf
	_ev("lanca", charge)
	_go("voa")


## Ainda rolando no chão não dá para correr atrás do aparelho.
func livre() -> bool:
	return fl_t > float(e["Tr"]) * (0.12 if int(e["rol"]) == 0 else 0.5)


func _voa(dt: float) -> void:
	fl_t += dt
	var Tr := float(e["Tr"])
	if livre() and pegas == 0:
		var passo := Vector2(in_dir.x, in_dir.y).limit_length(1.0) * 2.0 * dt
		off -= passo
		andou += passo.length()
	var duas := int(e.get("duas", 0)) == 1
	var falta := maxf(0.0, off.length() - 0.18)
	var w := cw * clampf(1.0 - falta / 0.75, 0.0, 1.0)
	if pegas == 0:
		if hit_a and fl_ok == 0 and fl_t > Tr * 0.55:
			var er := absf(fl_t - Tr)
			if er <= w:
				fl_ok = 1
				e["er"] = er
			else:
				fl_ok = -1
				_diz("CEDO" if fl_t < Tr else ("LONGE DA MÃO" if w <= 0.0 else "TARDE"))
		if fl_t >= Tr and fl_ok == 1:
			pegas = 1
			fl_ok = 0
			_ev("pega")
			if not duas:
				_pegou()
		elif fl_t >= Tr + maxf(0.13, w):
			if fl_ok == 0:
				_diz("LONGE DA MÃO" if w <= 0.02 else "TARDE")
			_perde(maxf(0.35, off.length()))
	else:
		# a segunda maça vem logo atrás, na outra mão
		var T2 := Tr + 0.34
		if hit_b and fl_ok == 0:
			var er := absf(fl_t - T2)
			fl_ok = 1 if er <= cw * 1.1 else -1
			e["er2"] = er
		if fl_t >= T2 and fl_ok == 1:
			_ev("pega")
			_pegou()
		elif fl_t >= T2 + 0.17:
			_diz("A SEGUNDA CAIU")
			e["mao_p"] = 0
			_perde(0.5)


func _pegou() -> void:
	e["ok"] = true
	var er := maxf(float(e["er"]), float(e.get("er2", 0.0)))
	var q := clampf(1.0 - er / maxf(0.03, cw), 0.0, 1.0)
	_ded("Pegada imprecisa", 0.0 if q >= 0.35 else 0.1)
	# trajetória imprecisa: até um passo passa, dois descontam 0,1, três ou mais 0,3
	var passos := int(andou / 0.55)
	if passos >= 2:
		_ded("Passos para alcançar", 0.1 if passos == 2 else 0.3)
	forma(0.3 + 0.7 * q)
	_ev("fecha", 0.6 + 0.4 * q)
	_go("pos")


# ------------------------------------------------------------------ robô e rivais

func _sorte(chave: String, novo: Variant) -> bool:
	if aip.get(chave + "_k") == novo:
		return false
	aip[chave + "_k"] = novo
	return true


func ai() -> Array:
	var a := false
	var b := false
	var d := Vector2.ZERO
	var h := clampf(hab("aparelho"), 0.0, 1.0)
	aip["hd"] = float(aip.get("hd", 0.0)) - 1.0 / 60.0
	if st == "faz":
		match str(e["t"]):
			"rolo":
				if _sorte("rn", int(T / 0.16)):
					aip["r1"] = rng.randfn(0.0, (1.0 - h) * 0.42)
					aip["r2"] = rng.randfn(0.0, (1.0 - clampf(hab("equilibrio"), 0.0, 1.0)) * 0.95)
				d.x = clampf((VIDEAL + float(aip["r1"]) - vx) * 4.0 + 0.40 * cos(PI * sx), -1.0, 1.0)
				d.y = -clampf(ly * 3.4 + lv * 1.5 + float(aip["r2"]), -1.0, 1.0)
			"palma":
				if _sorte("pn", int(T / 0.16)):
					var sg := 0.12 + (1.0 - clampf(hab("equilibrio"), 0.0, 1.0)) * 2.0
					aip["p1"] = Vector2(rng.randfn(0.0, sg), rng.randfn(0.0, sg))
				d = -(bp * 2.6 + bv * 1.1 + (aip["p1"] as Vector2)).limit_length(1.0)
				a = bp.length() > 0.84 and not in_a
			"quica":
				if _sorte("qn", "%d/%d/%d" % [i, qk, empty]):
					aip["qe"] = _err("aparelho") * 0.9
					aip["qs"] = 0.42 + _err("aparelho") * 1.1
				if seg_t >= 0.0:
					a = seg_t < float(aip["qs"])
				elif bz > 0.45 and not pumped:
					a = not in_a and bvz < 2.5 and falta_quique() <= float(aip["qe"]) + 0.02 and (bvz <= 0.6 or not alto)
			"corda":
				if _sorte("cn", "%d/%d" % [i, int(ra[0])]):
					aip["ce"] = _err("execucao") * 1.0
				a = jt < 0.0 and falta_aro() <= TJ * 0.5 + float(aip["ce"]) and not in_a
				var meio := lerpf(float(e["lo"]), float(e["hi"]), 0.5)
				d.y = 1.0 if float(rw[0]) < meio - 0.06 else (-1.0 if float(rw[0]) > meio + 0.1 else 0.0)
			"gira":
				if _sorte("gn", "%d/%d" % [i, int(floorf(float(ra[0]) + 0.5))]):
					aip["ge"] = _err("aparelho") * 0.9
					aip["gp"] = false
				var alvo := lerpf(float(e["lo"]), float(e["hi"]), 0.55)
				var ph2 := wrapf(float(ra[0]), -0.5, 0.5)
				if not bool(aip["gp"]) and float(rw[0]) < alvo and ph2 >= float(aip["ge"]) and ph2 < 0.35:
					a = true
					aip["gp"] = true
				d.x = _ai_eq(0.6)
			"moinho":
				for k in 2:
					var n := int(floorf(float(ra[k]) + 0.5))
					if _sorte("mn%d" % k, "%d/%d" % [i, n]):
						aip["me%d" % k] = _err("aparelho") * 1.1
						aip["mp%d" % k] = false
					var f := wrapf(float(ra[k]), -0.5, 0.5)
					var outro := desencontro() * (1.0 if k == 0 else -1.0)
					# círculo adiantado leva o empurrão mais tarde, atrasado mais cedo
					if not bool(aip["mp%d" % k]) and f >= clampf(outro * 0.8, -0.14, 0.14) + float(aip["me%d" % k]) and f < 0.36 and float(aip["hd"]) < -0.02:
						aip["mp%d" % k] = true
						aip["dk"] = k
						aip["hd"] = 0.05
			"malab":
				for k in 2:
					var m: Dictionary = mal[k]
					if _sorte("jn%d" % k, "%d/%d" % [i, int(m["k"])]):
						aip["je%d" % k] = _err("aparelho") * 0.95
						aip["jp%d" % k] = false
					if not bool(aip["jp%d" % k]) and float(m["t"]) >= float(m["T"]) + float(aip["je%d" % k]) and float(aip["hd"]) < -0.02:
						aip["jp%d" % k] = true
						aip["dk"] = k
						aip["hd"] = 0.05
		if str(e["t"]) in ["moinho", "malab"] and float(aip["hd"]) > 0.0:
			d.x = -1.0 if int(aip["dk"]) == 0 else 1.0
	elif st == "carga":
		if _sorte("ci", i):
			aip["ce"] = _err("aparelho") * 1.2
			aip["fe"] = _err("aparelho")
			aip["fe2"] = _err("aparelho")
			aip["fd"] = 0.10 + 0.25 * (1.0 - h) + 0.1 * rng.randf()
		a = tt > 0.3 and charge < float(e["tz"]) + float(aip["ce"])
	elif st == "voa":
		if livre() and fl_t > float(aip.get("fd", 0.1)) and off.length() > 0.10:
			d = off.normalized() * minf(1.0, off.length() * 5.0)
		if pegas == 0:
			a = fl_t >= float(e["Tr"]) + float(aip.get("fe", 0.0)) and fl_ok == 0 and not in_a
		else:
			b = fl_t >= float(e["Tr"]) + 0.34 + float(aip.get("fe2", 0.0)) and fl_ok == 0 and not in_b
	return [a, b, d]


# ------------------------------------------------------------------ cena (gym_rit_cena.gd)

static func desenha(s: Routine, v: Routine.View, dt: float) -> void:
	GymRitCena.desenha(s, v, dt)


static func painel(s: Routine, h: Hud, p: GymRit) -> void:
	GymRitCena.painel(s, h, p)


## A rival saiu do tablado: o aparelho dela sai junto.
static func guarda(v: Routine.View) -> void:
	for n: Node3D in v.get_meta("pecas", []):
		n.visible = false
