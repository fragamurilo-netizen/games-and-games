extends RefCounted
## O machucado de um atleta, ponto por ponto (4.63). Cada golpe tem uma ferramenta, um lugar e uma força, e são eles que
## decidem se a pele corta, incha ou só avermelha. Daqui em diante a ferida vive: o corte enche de sangue, coagula, reabre
## quando a luva volta ao mesmo lugar e escorre para o olho; o inchaço continua crescendo depois do golpe e fecha a pálpebra.
##
## O que a medicina do esporte mediu e esta conta repete:
##   - a pele abre onde há osso logo embaixo (supercílio, maçã, nariz, testa) e a ferramenta é dura e estreita. Cotovelo e
##     joelho cortam muito mais que a luva de 4 onças, que corta mais que a de 10;
##   - perto de metade dos cortes do MMA é na sobrancelha e na pálpebra e um quarto em volta do olho;
##   - o soco reto faz o nariz sangrar muito mais do que corta;
##   - a pálpebra incha mais que qualquer outro ponto, e o volume cresce por minutos;
##   - pele inchada e pele ralada abrem mais fácil, vaselina faz a luva escorregar, esforço alto faz sangrar mais.
## As fontes estão em `docs/JOGABILIDADE_463.md`.
##
## Na luta jogada o motor tem um destes por atleta e a conta é esta. Na luta assistida quem manda são os números da
## simulação, e a tela monta o rosto a partir deles (`follow`). Sorteio próprio: nunca gasta o da luta.
##
## O ponto do rosto usa as medidas da pele: X positivo é a direita do atleta, Y sobe; a boca fica em -0,65 e a sobrancelha
## em 0,34. Uma unidade tem perto de 7,5 cm.

## Os oito pontos. Os quatro primeiros existem dos dois lados, os outros ficam no meio do rosto.
enum { BROW, UNDER, CHEEK, JAW, FOREHEAD, NOSE, MOUTH, CHIN }
## As linhas das tabelas de pele: lado direito, lado esquerdo e meio.
enum { RIGHT, LEFT, MIDDLE }
## Como a pele abriu: rasgada contra o osso, fatiada por cotovelo ou só esfolada.
enum { TORN, SLICED, GRAZED }

const CUTS := 6
## Rosto sem nada: o que a tela testa antes de desenhar.
const CM := 0.135
const EYE := Vector2(0.34, 0.08)

## Osso logo embaixo da pele, folga para inchar e quanto sangra, na ordem dos pontos.
const BONE: Array[float] = [1.16, 0.67, 0.66, 0.18, 0.50, 0.42, 0.0, 0.30]
const LOOSE: Array[float] = [0.95, 1.32, 0.92, 0.52, 0.40, 0.70, 0.84, 0.38]
const VESSEL: Array[float] = [1.0, 0.72, 0.70, 0.55, 1.12, 0.80, 0.85, 0.72]
const MARK: Array[float] = [1.0, 1.20, 1.22, 0.72, 0.56, 0.82, 0.90, 0.60]
## Segundos para um corte raso segurar metade do sangue sozinho.
const HOLD_S: Array[float] = [112.0, 100.0, 96.0, 88.0, 128.0, 96.0, 84.0, 90.0]
## O meio de cada ponto (do lado direito) e o quanto o golpe se espalha em volta.
const AT: Array[Vector2] = [Vector2(0.36, 0.33), Vector2(0.36, -0.10), Vector2(0.54, -0.19), Vector2(0.60, -0.62),
	Vector2(0.0, 0.72), Vector2(0.0, 0.05), Vector2(0.0, -0.63), Vector2(0.0, -0.93)]
const SPAN: Array[Vector2] = [Vector2(0.22, 0.05), Vector2(0.15, 0.05), Vector2(0.13, 0.08), Vector2(0.10, 0.17),
	Vector2(0.44, 0.15), Vector2(0.05, 0.10), Vector2(0.23, 0.07), Vector2(0.15, 0.06)]
## Da lesão para os quatro pontos do mapa de danos: supercílio, maçã e olho, nariz, boca.
const OLD: Array[int] = [0, 1, 1, 3, 0, 2, 3, 3]

## Ferramentas: [fio, dureza no nariz, inchaço, raspão]. O fio diz quanto da força vira corte.
const TOOL := {
	"luva": [0.27, 1.0, 1.0, 0.34],
	"costas": [0.36, 1.05, 0.9, 0.46],
	"martelo": [0.21, 0.85, 0.95, 0.20],
	"palma": [0.05, 0.55, 0.5, 0.10],
	"cotovelo": [1.0, 1.45, 0.66, 0.30],
	"joelho": [0.66, 1.6, 1.05, 0.16],
	"canela": [0.52, 1.25, 1.2, 0.18],
	"pe": [0.36, 1.2, 1.0, 0.20],
	"cabeca": [0.92, 1.4, 1.0, 0.10],
}
## Onde cada família de golpe costuma cair, na ordem dos pontos.
const WHERE := {
	"reto": [0.10, 0.14, 0.15, 0.05, 0.09, 0.27, 0.15, 0.05],
	"arco": [0.18, 0.13, 0.27, 0.27, 0.02, 0.05, 0.05, 0.03],
	"sobe": [0.05, 0.05, 0.06, 0.09, 0.00, 0.17, 0.22, 0.36],
	"cai": [0.23, 0.13, 0.24, 0.19, 0.09, 0.06, 0.04, 0.02],
	"cotovelo": [0.43, 0.09, 0.20, 0.06, 0.10, 0.08, 0.02, 0.02],
	"cotovelo_sobe": [0.30, 0.07, 0.13, 0.05, 0.06, 0.16, 0.08, 0.15],
	"cotovelo_cai": [0.36, 0.05, 0.13, 0.02, 0.33, 0.10, 0.01, 0.00],
	"chute": [0.18, 0.08, 0.26, 0.37, 0.05, 0.03, 0.02, 0.01],
	"pisao": [0.05, 0.05, 0.08, 0.05, 0.05, 0.30, 0.22, 0.20],
	"joelho": [0.22, 0.08, 0.17, 0.08, 0.09, 0.20, 0.09, 0.07],
	"martelo": [0.20, 0.10, 0.22, 0.06, 0.10, 0.22, 0.08, 0.02],
	"chao": [0.15, 0.13, 0.25, 0.19, 0.04, 0.13, 0.08, 0.03],
	"cabeca": [0.44, 0.04, 0.15, 0.02, 0.27, 0.06, 0.02, 0.00],
}
## Chance de o golpe cair do lado de onde veio a mão. O resto passa para o outro lado do rosto.
const TRUE_SIDE := {"reto": 0.66, "arco": 0.94, "sobe": 0.58, "cai": 0.90, "cotovelo": 0.92, "cotovelo_sobe": 0.62, "cotovelo_cai": 0.72,
	"chute": 0.96, "pisao": 0.55, "joelho": 0.55, "martelo": 0.62, "chao": 0.74, "cabeca": 0.50}
## Golpes que chegam pelo outro lado: o corpo girou, ou a perna passou e voltou.
const TURNED := ["cotovelada_giratoria", "backfist", "chute_rodado", "chute_meia_lua", "chute_voador", "chute_gancho", "chute_giratorio", "cotovelada_volta"]

## Força de um golpe médio em cada esporte: um direto comum vale perto de 0,65 e um golpe de nocaute passa de 1,5.
const FORCE := {"mma": 0.62, "boxe": 0.95}
## Profundidade 1 é o osso. O mapa antigo mede a profundidade e o inchaço numa escala própria de cada esporte (`ring_doctor.gd`).
const DEPTH := {"mma": 0.95, "boxe": 0.62}
const PUFF := {"mma": Vector2(0.60, 1.24), "boxe": Vector2(0.44, 1.04)}
## Volume em volta do olho em que a pálpebra começa a fechar e em que fecha.
const SHUT := Vector2(0.34, 0.82)

## Limiar e chance de a pele abrir.
const SKIN := 0.105
const OPENS := 0.36
## Quanto cada golpe incha, marca e rala.
const SWELLS := 0.130
const MARKS := 0.20
const SCRAPES := 0.26
## O que aparece na hora e o que ainda vem, com o tempo em segundos.
const NOW := 0.26
const SPREAD_S := 92.0
## De vermelho a roxo.
const RIPE_S := 250.0
## Com que pressa a toalha limpa o rosto na tela, por segundo.
const MOP := 0.55

## Luvas: 4 onças no MMA. No boxe a de 8 corta mais que a de 12.
var ounces := 4.0
var sport := "mma"

## Cortes, em lugares fixos: (x, y, ângulo em radianos, comprimento em cm). Comprimento 0 é lugar vago.
var cut_at := PackedVector4Array()
## (profundidade, abertura, fluxo, segundos desde que abriu). A abertura só cresce: o que fecha é o fluxo.
var cut_now := PackedVector4Array()
## (sangue que já escorreu, quanto dele secou, quanto o canto acabou de limpar, vaselina por cima).
var cut_past := PackedVector4Array()
var cut_kind := PackedInt32Array()
## Só desta conta: (coágulo, o que o cutman fechou, ponto do rosto, sem uso).
var cut_body := PackedVector4Array()
## Pele por região: [direita] e [esquerda] são supercílio, embaixo do olho, maçã e mandíbula; [meio] é testa, nariz, boca e queixo.
var swell := PackedVector4Array()
var edema := PackedVector4Array()
var bruise := PackedVector4Array()
var ripe := PackedVector4Array()
var raw := PackedVector4Array()
## Pálpebra fechada e sangue dentro do olho: direito e esquerdo.
var lids := Vector2.ZERO
var eyes := Vector2.ZERO
## (desvio de -1 a 1, quebrado, fluxo da narina direita, fluxo da esquerda).
var nose := Vector4.ZERO
## (saiu da narina direita, da esquerda, da boca, quanto disso secou).
var nose_past := Vector4.ZERO
## (quanto o nariz quer sangrar por narina, coágulo, o que o algodão segurou).
var nose_body := Vector4.ZERO
## (sangue na boca, lábio aberto).
var mouth := Vector2.ZERO
## Membros, direito e esquerdo: coxa, panturrilha, costela e antebraço.
var limbs := PackedVector4Array()
## Sangue que passou para outro lugar, [0] o próprio e [1] o do adversário: luva direita, luva esquerda, peito e calção.
var stain := PackedVector4Array()
## Vaselina por região, na mesma ordem da pele. O canto passa antes da luta e em cada intervalo.
var grease := PackedVector4Array()
## Quanto cada olho enxerga agora, direito e esquerdo: a pálpebra fechada e o sangue juntos.
var seeing := Vector2.ONE
## Muda quando há o que desenhar de novo.
var rev := 0
## Muda só quando algo aconteceu de uma vez (golpe, canto, luva no olho). O resto a tela acompanha com o mesmo `step`.
var news := 0

## A pele de cada um: há quem corte fácil e há quem inche fácil, a carreira inteira. Cicatriz velha abre antes da pele nova.
var thin := 1.0
var puffy := 1.0

var _rng := RandomNumberGenerator.new()


## `who` é o número do atleta e `miles` o castigo que ele já levou na carreira, de 0 a 1.
func skin_of(who: int, miles := 0.0) -> void:
	var a := float(absi(hash([who, "pele"])) % 1000) / 1000.0
	var b := float(absi(hash([who, "incha"])) % 1000) / 1000.0
	thin = lerpf(0.74, 1.42, a * a * 0.55 + a * 0.45) * (1.0 + 0.22 * clampf(miles, 0.0, 1.0))
	puffy = lerpf(0.72, 1.45, b * b * 0.55 + b * 0.45)


func _init(which := "mma", seed_value := 0, oz := 0.0) -> void:
	sport = which
	ounces = oz if oz > 0.0 else (10.0 if which == "boxe" else 4.0)
	_rng.seed = seed_value
	clear()


func clear() -> void:
	for list: PackedVector4Array in [cut_at, cut_now, cut_past, cut_body]:
		list.clear()
		list.resize(CUTS)
	cut_kind.clear()
	cut_kind.resize(CUTS)
	for list: PackedVector4Array in [swell, edema, bruise, ripe, raw]:
		list.clear()
		list.resize(3)
	grease = PackedVector4Array([Vector4(0.85, 0.45, 0.80, 0.10), Vector4(0.85, 0.45, 0.80, 0.10), Vector4(0.35, 0.75, 0.10, 0.10)])
	limbs.clear()
	limbs.resize(2)
	stain.clear()
	stain.resize(2)
	lids = Vector2.ZERO
	eyes = Vector2.ZERO
	nose = Vector4.ZERO
	nose_past = Vector4.ZERO
	nose_body = Vector4.ZERO
	mouth = Vector2.ZERO
	seeing = Vector2.ONE
	_tell()


## Cada round recomeça o sorteio daqui. Carregar a carreira no meio da luta dá o mesmo round.
func reseed(seed_value: int) -> void:
	_rng.seed = seed_value


# --- O golpe ------------------------------------------------------------------------------

static func row_of(part: int, side: int) -> int:
	return side if part < FOREHEAD else MIDDLE


func puff(part: int, side: int) -> float:
	return swell[row_of(part, side)][part % 4]


static func family_of(kind: String, ground := false) -> String:
	if kind.begins_with("cotovel"):
		if kind in ["cotovelada_subida", "cotovelada_ascendente"]:
			return "cotovelo_sobe"
		return "cotovelo_cai" if kind == "cotovelada_descendente" or kind == "cotovelada" and ground else "cotovelo"
	if kind.begins_with("joelhada"):
		return "joelho"
	if kind == "cabecada":
		return "cabeca"
	if kind == "martelo":
		return "martelo"
	if kind.begins_with("chute"):
		return "pisao" if kind.contains("frontal") or kind.contains("lateral") or kind == "chute_machado" else "chute"
	if ground:
		return "chao"
	if kind.begins_with("uppercut") or kind == "soco_bolo":
		return "sobe"
	if kind.begins_with("overhand"):
		return "cai"
	if kind.begins_with("gancho") or kind.begins_with("cruzado") or kind == "backfist":
		return "arco"
	return "reto"


static func tool_of(kind: String) -> String:
	if kind.begins_with("cotovel"):
		return "cotovelo"
	if kind.begins_with("joelhada"):
		return "joelho"
	if kind == "cabecada":
		return "cabeca"
	if kind.begins_with("chute"):
		return "pe" if kind.contains("frontal") or kind.contains("lateral") or kind in ["chute_machado", "chute_gancho", "chute_meia_lua", "chute_rodado"] else "canela"
	match kind:
		"martelo": return "martelo"
		"backfist": return "costas"
		"palmada": return "palma"
	return "luva"


## O lado de quem levou: a mão esquerda chega pela direita dele. 1 é a direita do atleta, -1 a esquerda.
static func flank_of(kind: String, hand: float) -> float:
	return hand if kind in TURNED else -hand


## O acolchoado muda o fio da luva. Cotovelo, joelho e canela não têm luva.
func padding() -> float:
	return 1.0 if sport == "mma" else 0.98 * pow(10.0 / ounces, 1.15)


## Um golpe que entrou na cabeça. `force` vem na medida do motor, `clean` é o quanto pegou em cheio, `hand` o membro de quem
## bateu (1 direito, -1 esquerdo) e `aim` a vontade de acertar um corte que já está aberto. `gash` maior que zero abre um
## corte dessa profundidade sem sorteio (choque de cabeças). `seen` é o ponto do mapa antigo que a simulação já escolheu:
## com ele o golpe marca e incha ali, e quem abre corte é ela. `known` é o lugar que a fita de uma luta jogada guardou.
## Devolve o que o golpe fez.
func strike(kind: String, force: float, clean: float, hand: float, ground := false, aim := 0.0, gash := 0.0, seen := -1, known := Vector2.INF) -> Dictionary:
	var e := maxf(0.0, force) / float(FORCE[sport])
	var q := clampf(clean, 0.0, 1.0)
	var family := family_of(kind, ground)
	var tool: Array = TOOL[tool_of(kind)]
	var soft_tool := tool_of(kind) in ["luva", "costas", "martelo", "palma"]
	var edge := float(tool[0]) * (padding() if soft_tool else 1.0)
	var hard := float(tool[1]) * (0.80 if soft_tool and sport == "boxe" else 1.0)
	var flank := signf(flank_of(kind, hand))
	if flank == 0.0 or _rng.randf() > float(TRUE_SIDE[family]):
		flank = -flank if flank != 0.0 else (1.0 if _rng.randf() < 0.5 else -1.0)
	if known.is_finite() and absf(known.x) > 0.02:
		flank = signf(known.x)
	var part := _pick(WHERE[family], seen) if not known.is_finite() else _nearest(known, seen)
	var spot := _place(part, flank) if not known.is_finite() else known
	var wanted := _sought(flank, aim)
	if wanted >= 0:
		part = int(cut_body[wanted].z)
		spot = Vector2(cut_at[wanted].x, cut_at[wanted].y) + Vector2(_rng.randf_range(-0.09, 0.09), _rng.randf_range(-0.07, 0.07))
		if absf(spot.x) > 0.02:
			flank = signf(spot.x)
	var side := RIGHT if flank > 0.0 else LEFT
	var row := row_of(part, side)
	var col := part % 4
	var out := {"part": part, "flank": int(flank), "spot": spot, "burst": _burst(spot, part, e, q), "cut": -1, "opened": false, "again": false, "nose": "", "lip": false,
		"family": family, "e": e}

	# A pele abre onde o osso está logo embaixo, e mais fácil depois de inchada, ralada ou marcada.
	var load := e * lerpf(0.40, 1.0, q)
	var tender := 1.0 + 0.55 * swell[row][col] + 0.42 * raw[row][col] + 0.20 * bruise[row][col]
	var slick := 1.0 - 0.40 * grease[row][col]
	var stress := e * edge * (0.50 + 0.50 * q) * BONE[part] * tender * slick * thin
	var closed := _shut_cuts()
	var hurt := _tear(spot, e, edge, q, slick)
	if hurt >= 0:
		out.cut = hurt
		# O que o tempo ou o canto já tinham fechado voltou a correr.
		out.again = closed[hurt] > 0.62 and _shut_cuts()[hurt] < 0.45 and supply(hurt) > 0.22
	elif gash > 0.0 or seen < 0 and _rng.randf() < clampf((stress - SKIN) * OPENS, 0.0, 0.62):
		var deep := gash if gash > 0.0 else clampf(0.13 + 0.52 * stress * lerpf(0.45, 1.25, _rng.randf()) + 0.10 * maxf(0.0, e - 1.0), 0.10, 0.92)
		out.cut = _open(part, side, spot, deep, SLICED if edge > 0.6 and tool_of(kind) == "cotovelo" else TORN, family)
		out.opened = true
	_shake_clots(spot, side, e * q)

	# Nariz: o soco reto faz sangrar; quebrar pede força em cheio.
	if seen >= 0:
		pass
	elif part == NOSE:
		out.nose = _bleed_nose(e * lerpf(0.40, 1.0, q) * hard, flank)
	elif part == MOUTH:
		out.lip = _split_lip(load * (0.75 + 0.25 * hard))

	# Inchaço: um pouco na hora, o resto nos minutos seguintes. Perto do olho quase tudo vira volume.
	var volume := load * LOOSE[part] * float(tool[2]) * SWELLS
	_puff_up(part, side, volume)
	match part:
		CHEEK: _puff_up(UNDER, side, volume * 0.34)
		UNDER: _puff_up(CHEEK, side, volume * 0.16)
		BROW: _puff_up(UNDER, side, volume * 0.14)
		NOSE:
			if nose.y > 0.0:
				_puff_up(UNDER, RIGHT, volume * 0.30)
				_puff_up(UNDER, LEFT, volume * 0.30)
	_mark(row, col, load * MARK[part] * MARKS)
	raw[row] = _with(raw[row], col, 1.0 - (1.0 - raw[row][col]) * exp(-e * (1.12 - q) * float(tool[3]) * SCRAPES))
	grease[row] = _with(grease[row], col, grease[row][col] * exp(-0.085 * (0.4 + e)))
	_lids()
	_tell()
	return out


func _tell() -> void:
	rev += 1
	news += 1


## Sorteia o ponto pelos pesos da família. Com `seen`, só entre os que moram naquele ponto do mapa antigo.
func _pick(weights: Array, seen := -1) -> int:
	var total := 1.0
	if seen >= 0:
		total = 0.0
		for i in weights.size():
			total += float(weights[i]) + 0.004 if OLD[i] == seen else 0.0
	var roll := _rng.randf() * total
	for i in weights.size():
		if seen >= 0 and OLD[i] != seen:
			continue
		roll -= float(weights[i]) + (0.004 if seen >= 0 else 0.0)
		if roll < 0.0:
			return i
	return CHEEK if seen < 0 else OLD.find(seen)


## De que ponto é este lugar do rosto.
static func _nearest(at: Vector2, seen := -1) -> int:
	var best := -1
	var least := INF
	for i in AT.size():
		if seen >= 0 and OLD[i] != seen:
			continue
		var gap := ((Vector2(absf(at.x), at.y) - AT[i]) / (SPAN[i] + Vector2(0.06, 0.06))).length_squared()
		if gap < least:
			least = gap
			best = i
	return best


## Um lugar dentro do ponto, mais provável no meio.
func _place(part: int, flank: float) -> Vector2:
	var j := Vector2(_rng.randf() + _rng.randf() - 1.0, _rng.randf() + _rng.randf() - 1.0)
	var p := AT[part] + j * SPAN[part]
	if part >= FOREHEAD:
		return Vector2(lerpf(j.x, absf(j.x), 0.62) * SPAN[part].x * flank, p.y)
	if part == BROW:
		p.y += 0.02 - 0.85 * (p.x - 0.34) * (p.x - 0.34)
		if _rng.randf() < 0.19:
			# Desce da sobrancelha para a pálpebra de cima.
			p.y = 0.215 + 0.03 * j.y
	return Vector2(p.x * flank, p.y)


## Quem procura o corte do outro encontra, se a mão chega por aquele lado.
func _sought(flank: float, aim: float) -> int:
	if aim <= 0.0:
		return -1
	var best := -1
	var most := 0.0
	for i in CUTS:
		if cut_at[i].w <= 0.0 or cut_at[i].x * flank < -0.06:
			continue
		var worth := cut_now[i].x + cut_now[i].z
		if worth > most:
			most = worth
			best = i
	return best if best >= 0 and _rng.randf() < aim else -1


static func _with(v: Vector4, i: int, value: float) -> Vector4:
	v[i] = value
	return v


func _puff_up(part: int, side: int, volume: float) -> void:
	var row := row_of(part, side)
	var col := part % 4
	var room := maxf(0.0, 1.0 - swell[row][col] - edema[row][col])
	# Tecido já inchado tem os vasos abertos: a mesma luva faz mais volume.
	var gained := room * (1.0 - exp(-volume * puffy * (1.0 + 2.4 * (swell[row][col] + edema[row][col]))))
	swell[row] = _with(swell[row], col, swell[row][col] + gained * NOW)
	edema[row] = _with(edema[row], col, edema[row][col] + gained * (1.0 - NOW))


## Marca nova em cima de marca velha puxa a cor de volta para o vermelho.
func _mark(row: int, col: int, dose: float) -> void:
	var before := bruise[row][col]
	var after := 1.0 - (1.0 - before) * exp(-dose)
	bruise[row] = _with(bruise[row], col, after)
	ripe[row] = _with(ripe[row], col, ripe[row][col] * before / maxf(after, 0.001))


# --- Cortes -------------------------------------------------------------------------------

func has_cut(i: int) -> bool:
	return cut_at[i].w > 0.0


## Distância do golpe até a beirada do corte, em unidades do rosto.
func _gap(i: int, spot: Vector2) -> float:
	return maxf(0.0, spot.distance_to(Vector2(cut_at[i].x, cut_at[i].y)) - 0.5 * cut_at[i].w * CM)


## Quanto cada corte está fechado, pelo coágulo ou pela mão do cutman.
func _shut_cuts() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in CUTS:
		out.append(1.0 - (1.0 - cut_body[i].x) * (1.0 - cut_body[i].y) if has_cut(i) else 0.0)
	return out


## Golpe em cima de um corte aberto: a beirada cede, o coágulo sai e ele sangra de novo. Devolve o corte atingido.
func _tear(spot: Vector2, e: float, edge: float, q: float, slick: float) -> int:
	var best := -1
	var most := 0.0
	for i in CUTS:
		if not has_cut(i):
			continue
		var near := 1.0 - smoothstep(0.03, 0.24, _gap(i, spot))
		if near > most:
			most = near
			best = i
	if best < 0 or most < 0.12:
		return -1
	var bite := most * e * (0.34 + 0.66 * sqrt(edge)) * (0.45 + 0.55 * q) * slick
	var now := cut_now[best]
	var body := cut_body[best]
	now.y = minf(1.0, now.y + 0.30 * bite * (1.0 - 0.55 * now.y))
	now.x = minf(1.0, now.x + 0.20 * bite * (1.0 - 0.60 * now.x))
	body.x *= 1.0 - minf(0.96, 1.25 * bite + 0.22 * most)
	body.y *= 1.0 - minf(1.0, 1.10 * bite + 0.10 * most)
	var at := cut_at[best]
	var longest := 2.0 if int(body.z) in [NOSE, MOUTH, CHIN] else 4.6
	at.w = minf(longest, at.w + 0.85 * bite * (1.0 - at.w / (longest + 0.6)))
	cut_at[best] = at
	cut_now[best] = now
	cut_body[best] = body
	return best


## O corte mais fundo abre mais um tanto e volta a correr.
func deepen(by: float) -> void:
	var worst := -1
	for i in CUTS:
		if has_cut(i) and (worst < 0 or cut_now[i].x > cut_now[worst].x):
			worst = i
	if worst < 0:
		return
	var now := cut_now[worst]
	now.x = minf(1.0, now.x + by)
	now.y = minf(1.0, now.y + 0.5 * by)
	cut_now[worst] = now
	cut_body[worst] = Vector4(0.0, 0.0, cut_body[worst].z, cut_body[worst].w)
	_tell()


## O tranco solta parte do coágulo dos outros cortes do mesmo lado, sem abrir mais nenhum.
func _shake_clots(spot: Vector2, side: int, blow: float) -> void:
	for i in CUTS:
		if has_cut(i) and (cut_at[i].x >= 0.0) == (side == RIGHT) and _gap(i, spot) > 0.24:
			cut_body[i] = _with(cut_body[i], 0, cut_body[i].x * (1.0 - minf(0.35, 0.10 * blow)))
	nose_body.z *= 1.0 - minf(0.25, 0.06 * blow)


func _open(part: int, side: int, spot: Vector2, deep: float, how: int, family: String) -> int:
	var slot := -1
	for i in CUTS:
		if not has_cut(i):
			slot = i
			break
	if slot < 0:
		# Rosto já cheio de cortes: o menor dá lugar se o novo for pior.
		slot = 0
		for i in range(1, CUTS):
			if cut_now[i].x * cut_at[i].w < cut_now[slot].x * cut_at[slot].w:
				slot = i
		if cut_now[slot].x >= deep:
			return slot
	var small := 0.55 if part in [NOSE, MOUTH, CHIN] else 1.0
	var length := clampf((0.55 + 2.0 * deep + (0.55 if how == SLICED else 0.0) + _rng.randf_range(-0.25, 0.35)) * small, 0.4, 4.6)
	cut_at[slot] = Vector4(spot.x, spot.y, _slant(part, spot, family), length)
	cut_now[slot] = Vector4(deep, clampf(0.16 + 0.34 * deep + _rng.randf_range(0.0, 0.10), 0.0, 1.0), 0.0, 0.0)
	cut_past[slot] = Vector4(0.0, 0.0, 0.0, grease[row_of(part, side)][part % 4])
	cut_body[slot] = Vector4(0.0, 0.0, float(part), 0.0)
	cut_kind[slot] = how
	return slot


## A direção do corte: a sobrancelha rasga no sentido do osso, a maçã sobe para a orelha, o lábio parte de pé. O cotovelo
## fatia no sentido em que passou. Do lado esquerdo do rosto o desenho é espelhado.
func _slant(part: int, spot: Vector2, family: String) -> float:
	var a := 0.0
	match part:
		BROW: a = lerpf(0.28, -0.42, clampf((absf(spot.x) - 0.12) / 0.46, 0.0, 1.0))
		UNDER: a = 0.10
		CHEEK: a = 0.48
		JAW: a = -0.70
		FOREHEAD: a = _rng.randf_range(-0.7, 0.7)
		NOSE: a = _rng.randf_range(-0.35, 0.35)
		MOUTH: a = 1.40
		CHIN: a = 0.10
	match family:
		"cotovelo": a = lerpf(a, 0.25, 0.5)
		"cotovelo_sobe": a = lerpf(a, 1.15, 0.6)
		"cotovelo_cai": a = lerpf(a, 1.05, 0.6)
	a += _rng.randf_range(-0.24, 0.24)
	return a if spot.x >= 0.0 else -a


## Sangue que salta com o golpe: só existe onde já havia sangue na pele.
func _burst(spot: Vector2, part: int, e: float, q: float) -> float:
	var wet := 0.0
	for i in CUTS:
		if has_cut(i):
			var near := 1.0 - smoothstep(0.05, 0.34, _gap(i, spot))
			wet = maxf(wet, near * (cut_now[i].z + 0.45 * cut_past[i].x * (1.0 - cut_past[i].y) * (1.0 - cut_past[i].z)))
	if part in [NOSE, MOUTH, CHIN]:
		wet = maxf(wet, 0.85 * (nose.z + nose.w) * 0.5 + 0.30 * (nose_past.x + nose_past.y) * (1.0 - nose_past.w))
		wet = maxf(wet, 0.60 * mouth.x)
	return clampf(wet * (0.30 + 0.75 * e * (0.45 + 0.55 * q)), 0.0, 1.0) if wet > 0.03 else 0.0


# --- Nariz e boca -------------------------------------------------------------------------

func _bleed_nose(blow: float, flank: float) -> String:
	var what := ""
	var open := maxf(nose_body.x, nose_body.y)
	if nose.y <= 0.0 and _rng.randf() < clampf((blow - 0.98) * 0.42, 0.0, 0.45):
		_break_nose(blow, flank)
		return "quebra"
	if nose.y > 0.0:
		nose.x = clampf(nose.x - flank * 0.07 * blow, -1.0, 1.0)
	if _rng.randf() < clampf((blow - 0.40) * 0.33 + 0.20 * open, 0.0, 0.80):
		var first := 0 if flank > 0.0 else 1
		var gain := 0.16 + 0.34 * blow * _rng.randf_range(0.6, 1.25)
		what = "sangra" if open <= 0.02 else ""
		nose_body[first] = minf(1.0, nose_body[first] + gain)
		if _rng.randf() < 0.42:
			nose_body[1 - first] = minf(1.0, nose_body[1 - first] + gain * 0.6)
		nose_body.z *= maxf(0.0, 1.0 - 0.9 * blow)
		nose_body.w *= maxf(0.0, 1.0 - 0.7 * blow)
	return what


## Entorta para o lado oposto ao da mão e sangra pelas duas narinas.
func _break_nose(blow: float, flank: float) -> void:
	nose.y = 1.0
	nose.x = -flank * clampf(0.30 + 0.34 * (blow - 0.8) + _rng.randf_range(-0.12, 0.25), 0.18, 1.0)
	nose_body.x = maxf(nose_body.x, 0.78)
	nose_body.y = maxf(nose_body.y, 0.70)
	nose_body.z = 0.0
	nose_body.w *= 0.3
	_puff_up(NOSE, MIDDLE, 0.34)


func _split_lip(load: float) -> bool:
	if _rng.randf() >= clampf((load - 0.36) * 0.40 + 0.16 * mouth.y, 0.0, 0.6):
		return false
	var fresh := mouth.y <= 0.02
	mouth.y = minf(1.0, mouth.y + 0.14 + 0.24 * load)
	mouth.x = minf(1.0, mouth.x + 0.12 + 0.20 * load)
	return fresh


# --- Corpo, pernas e braços ---------------------------------------------------------------

## `lead` é a perna da frente de quem levou (1 direita, -1 esquerda): é nela que o chute baixo bate.
func bruise_body(zone: String, kind: String, force: float, clean: float, hand: float, lead: float) -> int:
	var e := maxf(0.0, force) / float(FORCE[sport]) * lerpf(0.45, 1.0, clampf(clean, 0.0, 1.0))
	var right := flank_of(kind, hand) > 0.0
	var col := 2
	if zone == "legs" or zone == "leg":
		right = lead > 0.0
		col = 1 if kind.contains("panturrilha") or kind == "chute_lateral_perna" else 0
	var row := 0 if right else 1
	limbs[row] = _with(limbs[row], col, 1.0 - (1.0 - limbs[row][col]) * exp(-e * (0.16 if col == 2 else 0.20)))
	_tell()
	return 1 if right else -1


## O golpe parou no braço: o antebraço marca, e a própria luva encosta no rosto molhado.
func guarded(kind: String, force: float, hand: float) -> void:
	var row := 0 if flank_of(kind, hand) > 0.0 else 1
	var hard := 1.0 if tool_of(kind) in ["canela", "pe", "cotovelo", "joelho"] else 0.34
	limbs[row] = _with(limbs[row], 3, 1.0 - (1.0 - limbs[row].w) * exp(-maxf(0.0, force) / float(FORCE[sport]) * hard * 0.16))
	stain[0] = _with(stain[0], row, _soak(stain[0][row], 0.035 * wetness()))
	_tell()


static func _soak(now: float, more: float) -> float:
	return minf(1.0, now + more * (1.0 - 0.8 * now))


## Sangue molhado no rosto agora, de 0 a 1.
func wetness() -> float:
	var total := 0.5 * (nose.z + nose.w) + 0.4 * mouth.x
	for i in CUTS:
		if has_cut(i):
			total += cut_now[i].z + 0.5 * cut_past[i].x * (1.0 - cut_past[i].y) * (1.0 - cut_past[i].z)
	return minf(1.0, total)


## Esta luva bateu no rosto molhado do outro. `hand` 1 é a direita.
func bloody_glove(hand: float, wet: float, e: float) -> void:
	if wet <= 0.02:
		return
	var i := 0 if hand > 0.0 else 1
	stain[1] = _with(stain[1], i, _soak(stain[1][i], 0.22 * wet * minf(1.4, 0.35 + e)))
	_tell()


## Corpo a corpo no clinch ou no chão: o rosto de um suja o peito do outro. `other` é o machucado do adversário.
func rub(other: RefCounted, dt: float, ground := false) -> void:
	var wet: float = other.wetness()
	if wet <= 0.02:
		return
	stain[1] = _with(stain[1], 2, _soak(stain[1].z, dt * wet * 0.020))
	if ground:
		stain[1] = _with(stain[1], 3, _soak(stain[1].w, dt * wet * 0.009))


# --- O tempo ------------------------------------------------------------------------------

## `strain` é o esforço de 0 a 1 (coração acelerado sangra mais), `lying` de costas no chão, `resting` sentado no banco.
func step(dt: float, strain: float, lying := false, resting := false) -> void:
	if dt <= 0.0:
		return
	var pump := lerpf(0.80, 1.20, clampf(strain, 0.0, 1.0)) * (0.62 if resting else 1.0)
	var calm := lerpf(1.25, 0.58, clampf(strain, 0.0, 1.0)) * (1.9 if resting else 1.0)
	var drip := Vector2.ZERO
	var running := 0.0
	for i in CUTS:
		if not has_cut(i):
			continue
		var at := cut_at[i]
		var now := cut_now[i]
		var body := cut_body[i]
		var part := int(body.z)
		body.x = 1.0 - (1.0 - body.x) * exp(-dt * calm * 0.693 / (HOLD_S[part] * (1.0 + 1.6 * now.x)))
		var want := supply(i) * pump * (1.0 - body.x) * (1.0 - 0.94 * body.y)
		# A pele leva um instante para encher de sangue.
		now.z = lerpf(now.z, clampf(want, 0.0, 1.0), 1.0 - exp(-dt / 1.3))
		now.w += dt
		cut_now[i] = now
		cut_body[i] = body
		cut_past[i] = _spill(cut_past[i], now.z, dt)
		running += now.z
		if at.y > EYE.y + 0.05 and not lying:
			# O corte em cima do olho pinga dentro dele. Mais perto do meio do olho, mais rápido.
			var close := 1.0 - smoothstep(0.10, 0.42, absf(absf(at.x) - EYE.x))
			if part == FOREHEAD:
				close = 0.35 * smoothstep(0.05, 0.20, absf(at.x))
			if at.x >= 0.0:
				drip.x += now.z * close
			else:
				drip.y += now.z * close
	_run_nose(dt, pump, calm, lying)
	running += 0.5 * (nose.z + nose.w)
	# Piscar e a lágrima lavam o olho devagar.
	var wash := 0.30 if resting else 0.052
	eyes.x = clampf(eyes.x + dt * (0.13 * drip.x * (1.0 - eyes.x) - wash * eyes.x), 0.0, 1.0)
	eyes.y = clampf(eyes.y + dt * (0.13 * drip.y * (1.0 - eyes.y) - wash * eyes.y), 0.0, 1.0)
	var spread := 1.0 - exp(-dt / SPREAD_S)
	var age := 1.0 - exp(-dt / RIPE_S)
	for r in 3:
		swell[r] += edema[r] * spread
		edema[r] *= 1.0 - spread
		ripe[r] += (Vector4.ONE - ripe[r]) * age
		raw[r] *= exp(-dt / 1400.0)
		grease[r] *= exp(-dt * (0.5 + strain) / 620.0)
	for i in CUTS:
		if has_cut(i):
			var part := int(cut_body[i].z)
			cut_past[i] = _with(cut_past[i], 3, grease[row_of(part, RIGHT if cut_at[i].x >= 0.0 else LEFT)][part % 4])
	if running > 0.02 and not resting:
		# O que pinga do queixo mancha o peito e depois o calção.
		stain[0] = _with(stain[0], 2, _soak(stain[0].z, dt * running * (0.0009 if lying else 0.0026)))
		stain[0] = _with(stain[0], 3, _soak(stain[0].w, dt * running * 0.0013 * smoothstep(0.15, 0.55, stain[0].z)))
	_lids()
	rev += 1


## Quanto sangue o corte tem para dar, sem coágulo nem canto.
func supply(i: int) -> float:
	var now := cut_now[i]
	return VESSEL[int(cut_body[i].z)] * (0.20 + 0.80 * now.x) * (0.52 + 0.48 * now.y) * clampf(cut_at[i].w / 2.3, 0.35, 1.28)


## O que sai de um corte fica no rosto: escorre, seca e volta a aparecer depois da toalha.
static func _spill(past: Vector4, flow: float, dt: float) -> Vector4:
	var gained := (1.0 - past.x) * (1.0 - exp(-dt * flow / 88.0))
	var total := past.x + gained
	past.y = past.y * past.x / maxf(total, 0.0001)
	past.x = total
	past.y += (1.0 - past.y) * (1.0 - exp(-dt * (0.0012 + 0.011 * (1.0 - clampf(flow * 2.4, 0.0, 1.0)))))
	past.z = maxf(0.0, past.z - dt * flow / 26.0)
	return past


func _run_nose(dt: float, pump: float, calm: float, lying: bool) -> void:
	if nose_body.x + nose_body.y > 0.0:
		# O nariz não fecha sozinho com ele lutando: diminui e continua pingando. O algodão do canto segura o resto.
		var top := 0.72 if nose.y <= 0.0 else 0.55
		nose_body.z += maxf(0.0, top - nose_body.z) * (1.0 - exp(-dt * calm * 0.693 / 150.0))
		var left := (1.0 - nose_body.z) * (1.0 - 0.92 * nose_body.w) * pump
		var k := 1.0 - exp(-dt / 1.6)
		nose.z = lerpf(nose.z, clampf(nose_body.x * left, 0.0, 1.0), k)
		nose.w = lerpf(nose.w, clampf(nose_body.y * left, 0.0, 1.0), k)
	var flow := nose.z + nose.w
	# De costas o sangue do nariz desce para a garganta.
	mouth.x = clampf(mouth.x + dt * ((0.016 if lying else 0.003) * flow + 0.011 * mouth.y * pump - 0.0075 * (1.0 + 2.0 * mouth.x)), 0.0, 1.0)
	if flow + mouth.x <= 0.001 and nose_past == Vector4.ZERO:
		return
	var before := nose_past.x + nose_past.y + nose_past.z
	nose_past.x += (1.0 - nose_past.x) * (1.0 - exp(-dt * nose.z / 92.0))
	nose_past.y += (1.0 - nose_past.y) * (1.0 - exp(-dt * nose.w / 92.0))
	nose_past.z += (1.0 - nose_past.z) * (1.0 - exp(-dt * maxf(0.0, mouth.x - 0.30) / 130.0))
	var after := nose_past.x + nose_past.y + nose_past.z
	nose_past.w = nose_past.w * before / maxf(after, 0.0001)
	nose_past.w += (1.0 - nose_past.w) * (1.0 - exp(-dt * (0.0012 + 0.011 * (1.0 - clampf(flow * 2.0, 0.0, 1.0)))))


## A pálpebra fecha com o volume que há em volta do olho. Embaixo dele pesa mais.
func _lids() -> void:
	lids = Vector2(shut(RIGHT), shut(LEFT))
	seeing = Vector2(_sight(lids.x, eyes.x), _sight(lids.y, eyes.y))


static func _sight(lid: float, wet: float) -> float:
	return (1.0 - 0.94 * smoothstep(0.30, 0.98, lid)) * (1.0 - 0.68 * smoothstep(0.12, 0.95, wet))


func bulk(side: int, later := 0.0) -> float:
	var v := swell[side] + edema[side] * later
	return 1.0 - (1.0 - 0.80 * minf(1.0, v.y)) * (1.0 - 0.62 * minf(1.0, v.x)) * (1.0 - 0.30 * minf(1.0, v.z))


func shut(side: int, later := 0.0) -> float:
	return clampf((bulk(side, later) - SHUT.x) / (SHUT.y - SHUT.x), 0.0, 1.0)


# --- O que isso muda na luta --------------------------------------------------------------

## Quanto ele enxerga de cada lado, de 0 a 1.
func sight(side: int) -> float:
	return seeing.x if side == RIGHT else seeing.y


## A falta que esse lado faz para ver um golpe chegar por ali: a mão em arco some do lado fechado, a reta ainda aparece.
func blind(flank: float, round_strike: bool) -> float:
	var here := 1.0 - sight(RIGHT if flank > 0.0 else LEFT)
	var other := 1.0 - sight(LEFT if flank > 0.0 else RIGHT)
	return here * (1.0 if round_strike else 0.50) + other * (0.10 if round_strike else 0.32)


## O que falta da vista toda. Um olho fechado já tira a noção de distância; os dois tiram quase tudo.
func haze() -> float:
	return clampf(1.0 - 0.42 * minf(seeing.x, seeing.y) - 0.58 * maxf(seeing.x, seeing.y), 0.0, 1.0)


## Nariz entupido de sangue: quanto do ar falta.
func stuffy() -> float:
	return clampf(0.30 * (nose.z + nose.w) + 0.34 * nose.y + 0.16 * mouth.x, 0.0, 0.8)


## Passar a luva no olho tira parte do sangue e suja a luva. `side` é o olho.
func wipe(side: int) -> void:
	var wet := eyes.x if side == RIGHT else eyes.y
	if side == RIGHT:
		eyes.x = wet * 0.28
	else:
		eyes.y = wet * 0.28
	stain[0] = _with(stain[0], 0 if side == RIGHT else 1, _soak(stain[0][0 if side == RIGHT else 1], 0.10 + 0.20 * wet))
	for i in CUTS:
		if has_cut(i) and (cut_at[i].x >= 0.0) == (side == RIGHT) and cut_at[i].y > EYE.y:
			cut_body[i] = _with(cut_body[i], 0, cut_body[i].x * 0.86)
	_lids()
	_tell()


## O olho com mais sangue: [lado, quanto].
func wettest() -> Vector2:
	return Vector2(RIGHT, eyes.x) if eyes.x >= eyes.y else Vector2(LEFT, eyes.y)


# --- O canto ------------------------------------------------------------------------------

## O minuto no banco: o coração desacelera, a toalha limpa e a pele continua inchando.
func rest(seconds := 60.0) -> void:
	towel()
	var left := seconds
	while left > 0.0:
		step(minf(4.0, left), lerpf(0.15, 0.60, left / maxf(1.0, seconds)), false, true)
		left -= 4.0


func towel() -> void:
	mop(1.0)
	_tell()


## A toalha tira o que dá para tirar. O calção e as luvas quase não lavam. `k` é o quanto dela já passou: a tela limpa aos
## poucos enquanto o cutman trabalha.
func mop(k: float) -> void:
	for i in CUTS:
		if has_cut(i) and cut_past[i].z < 0.88:
			cut_past[i] = _with(cut_past[i], 2, lerpf(cut_past[i].z, 0.88, k))
	nose_past *= Vector4(lerpf(1.0, 0.22, k), lerpf(1.0, 0.22, k), lerpf(1.0, 0.30, k), 1.0)
	mouth.x *= lerpf(1.0, 0.35, k)
	eyes *= lerpf(1.0, 0.10, k)
	var cloth := Vector4(0.72, 0.72, 0.45, 0.96)
	stain[0] *= Vector4.ONE.lerp(cloth, k)
	stain[1] *= Vector4.ONE.lerp(cloth, k)
	_lids()
	rev += 1


## Cotonete com adrenalina apertado dentro do corte.
func press(i: int, done: float) -> void:
	if not has_cut(i) or done <= 0.0:
		return
	var body := cut_body[i]
	body.x += (1.0 - body.x) * 0.72 * done
	body.y = maxf(body.y, 0.94 * done)
	cut_body[i] = body
	cut_now[i] = _with(cut_now[i], 2, cut_now[i].z * (1.0 - 0.86 * done))


## Algodão na narina.
func cotton(done: float) -> void:
	nose_body.z += (1.0 - nose_body.z) * 0.62 * done
	nose_body.w = maxf(nose_body.w, 0.92 * done)
	nose.z *= 1.0 - 0.9 * done
	nose.w *= 1.0 - 0.9 * done
	mouth.y = maxf(0.0, mouth.y * (1.0 - 0.15 * done))


## Ferro gelado: empurra o líquido para longe do olho e segura o que ainda vinha.
func ice(part: int, side: int, done: float) -> void:
	var row := row_of(part, side)
	var col := part % 4
	swell[row] = _with(swell[row], col, swell[row][col] * (1.0 - 0.34 * done))
	edema[row] = _with(edema[row], col, edema[row][col] * (1.0 - 0.80 * done))


func ice_eye(side: int, done: float) -> void:
	ice(BROW, side, done)
	ice(UNDER, side, done)
	ice(CHEEK, side, done)
	_lids()


func smear(part: int, side: int, done: float) -> void:
	var row := row_of(part, side)
	grease[row] = _with(grease[row], part % 4, maxf(grease[row][part % 4], 0.95 * done))


## A equipe sozinha: trabalha nos dois piores problemas e ainda encosta no terceiro. `skill` é a mão do cutman e `effort` o
## quanto do minuto foi para o rosto, de 0 a 1.
func treat(skill: float, effort := 1.0) -> void:
	var jobs := []
	for i in CUTS:
		if has_cut(i):
			jobs.append([1.3 * supply(i) * (1.0 - cut_body[i].x) + 0.25 * cut_now[i].x + (0.15 if cut_at[i].y > EYE.y else 0.0), "corte", i])
	if nose_body.x + nose_body.y > 0.03:
		jobs.append([0.7 * (nose_body.x + nose_body.y) * (1.0 - nose_body.z), "nariz", 0])
	for side in 2:
		if bulk(side, 1.0) > 0.08:
			jobs.append([1.1 * shut(side, 1.0) + 0.20 * bulk(side, 1.0), "gelo", side])
	jobs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for n in mini(3, jobs.size()):
		var done := lerpf(0.52, 0.96, clampf(skill, 0.0, 1.0)) * (1.0 if n == 0 else (0.85 if n == 1 else 0.45)) * effort
		match String(jobs[n][1]):
			"corte": press(jobs[n][2], done)
			"nariz": cotton(done)
			"gelo": ice_eye(jobs[n][2], done)
	for side in 2:
		for part: int in [BROW, UNDER, CHEEK]:
			smear(part, side, lerpf(0.55, 1.0, skill) * (0.55 if part == UNDER else 1.0) * lerpf(0.7, 1.0, effort))
	smear(NOSE, MIDDLE, lerpf(0.5, 0.95, skill) * lerpf(0.7, 1.0, effort))
	_lids()
	_tell()


## O trabalho feito com a mão (`cutman.gd`): ferro no supercílio e embaixo do olho, cotonete e vaselina nos quatro pontos.
func tend(care: Array) -> void:
	for k in 2:
		var side := puffed(k)
		if k == 0:
			ice(BROW, side, float(care[0]))
		else:
			ice(UNDER, side, float(care[1]))
			ice(CHEEK, side, float(care[1]))
	for k in 4:
		var done := float(care[2 + k])
		var i := chief(k)
		if k == 2 and (i < 0 or nose_body.x + nose_body.y > 0.02):
			cotton(done)
		if i >= 0:
			press(i, done)
		elif k == 3:
			mouth.y *= 1.0 - 0.3 * done
			mouth.x *= 1.0 - 0.8 * done
		_grease_over(k, float(care[6 + k]))
	_lids()
	_tell()


func _grease_over(k: int, done: float) -> void:
	for part in 8:
		if OLD[part] != k:
			continue
		for side in (2 if part < FOREHEAD else 1):
			smear(part, side, done)


## O pior corte de cada ponto do mapa antigo, ou -1. É nele que o cutman trabalha e é ele que o médico olha.
func chief(k: int) -> int:
	var best := -1
	var most := 0.0
	for i in CUTS:
		if has_cut(i) and OLD[int(cut_body[i].z)] == k:
			var worth := cut_now[i].x + 0.8 * cut_now[i].z + 0.3 * supply(i)
			if worth > most:
				most = worth
				best = i
	return best


## De que lado está o pior inchaço: 0 no supercílio, 1 embaixo do olho.
func puffed(k: int) -> int:
	var a := swell[RIGHT]
	var b := swell[LEFT]
	return RIGHT if (a.x if k == 0 else a.y + 0.6 * a.z) >= (b.x if k == 0 else b.y + 0.6 * b.z) else LEFT


## Onde cada trabalho do canto acontece: [lugar do corte ou do nariz, lugar do inchaço] para o ponto `k` do mapa antigo.
func work_at(k: int) -> Array:
	var i := chief(k)
	var at := Vector2.ZERO
	if i >= 0:
		at = Vector2(cut_at[i].x, cut_at[i].y)
	else:
		at = AT[[BROW, UNDER, NOSE, MOUTH][k]]
		if k < 2 and puffed(k) == LEFT:
			at.x = -at.x
		if k == 2:
			at.y = -0.24
	var lump := at
	if k < 2:
		lump = AT[BROW if k == 0 else UNDER]
		if puffed(k) == LEFT:
			lump.x = -lump.x
	return [at, lump]


## Quanto há para o ferro gelar ali, contando o que ainda vai inchar, na escala de trabalho do cutman (0 a 1,5).
func lump_at(k: int) -> float:
	if k > 1:
		return 0.0
	var side := puffed(k)
	var v := swell[side] + edema[side] * 0.6
	return clampf(1.25 * (v.x if k == 0 else v.y + 0.45 * v.z), 0.0, 1.5)


# --- O que os outros leem -----------------------------------------------------------------

## Volume em volta do olho na escala antiga do inchaço.
static func old_puff(b: float, which: String) -> float:
	var p: Vector2 = PUFF[which]
	return p.x * b / SHUT.x if b <= SHUT.x else p.x + (b - SHUT.x) / (SHUT.y - SHUT.x) * (p.y - p.x)


static func new_puff(old: float, which: String) -> float:
	var p: Vector2 = PUFF[which]
	return SHUT.x * old / p.x if old <= p.x else SHUT.x + (old - p.x) / (p.y - p.x) * (SHUT.y - SHUT.x)


## Os quatro pontos do mapa antigo: [profundidade, fluxo, marca, profundidade com o curativo], na escala do esporte.
func old_face() -> Array:
	var deep := [0.0, 0.0, 0.0, 0.0]
	var held := [0.0, 0.0, 0.0, 0.0]
	var run := [0.0, 0.0, 0.0, 0.0]
	var marks := [0.0, 0.0, 0.0, 0.0]
	for i in CUTS:
		if not has_cut(i):
			continue
		var k := OLD[int(cut_body[i].z)]
		var d := cut_now[i].x
		var closed := d * (1.0 - 0.42 * cut_body[i].y)
		deep[k] = maxf(deep[k], d) + 0.16 * minf(deep[k], d)
		held[k] = maxf(held[k], closed) + 0.16 * minf(held[k], closed)
		run[k] += cut_now[i].z
	var drip := maxf(nose_body.x, nose_body.y)
	if drip > 0.02:
		deep[2] = maxf(deep[2], 0.14 + 0.26 * drip)
		held[2] = maxf(held[2], (0.14 + 0.26 * drip) * (1.0 - 0.42 * nose_body.w))
	if nose.y > 0.0:
		var bent := 0.66 + 0.34 * smoothstep(0.35, 0.85, absf(nose.x))
		deep[2] = maxf(deep[2], bent)
		held[2] = maxf(held[2], bent)
	run[2] = minf(1.0, run[2] + 0.62 * (nose.z + nose.w))
	if mouth.y > 0.02:
		deep[3] = maxf(deep[3], 0.10 + 0.55 * mouth.y)
		held[3] = maxf(held[3], 0.10 + 0.55 * mouth.y)
		run[3] = minf(1.0, run[3] + 0.50 * mouth.x * minf(1.0, mouth.y * 2.0))
	var total := 0.0
	for k in 4:
		deep[k] = minf(1.05, deep[k]) * float(DEPTH[sport])
		held[k] = minf(deep[k], held[k] * float(DEPTH[sport]))
		total += run[k]
	if total > 1.0:
		for k in 4:
			run[k] /= total
	marks[0] = maxf(maxf(bruise[RIGHT].x, bruise[LEFT].x), 0.6 * bruise[MIDDLE].x)
	marks[1] = maxf(maxf(bruise[RIGHT].y, bruise[LEFT].y), maxf(bruise[RIGHT].z, bruise[LEFT].z))
	marks[2] = bruise[MIDDLE].y
	marks[3] = maxf(maxf(bruise[RIGHT].w, bruise[LEFT].w), maxf(bruise[MIDDLE].z, bruise[MIDDLE].w))
	return [deep, run, marks, held]


## Escreve no estado do motor os campos de sempre. O mapa de danos, o canto, o médico e os saves continuam lendo dali.
func fill(st: Dictionary) -> void:
	var face := old_face()
	var total := 0.0
	var cut := 0.0
	var lead := 0
	for k in 4:
		st.sites[k] = face[0][k]
		st.flows[k] = face[1][k]
		st.marks[k] = face[2][k]
		cut += face[3][k]
		total += face[1][k]
		if face[1][k] > face[1][lead]:
			lead = k
	# O total desconta o que o canto fechou: é nele que se vê se o curativo segurou.
	st.cut = cut if sport == "mma" else minf(1.0, cut)
	st.bleed = minf(1.0, total)
	if total > 0.0:
		st.source = lead
	st.peak = maxf(float(st.peak), float(st.bleed))
	var worst := RIGHT if bulk(RIGHT, 1.0) >= bulk(LEFT, 1.0) else LEFT
	st.swell = old_puff(bulk(worst), sport)
	st.edema = maxf(0.0, old_puff(bulk(worst, 1.0), sport) - float(st.swell))


## O lado de cada ponto do mapa antigo: 1 é a direita do atleta, 0 quando não há nada ali.
func old_sides() -> Vector4:
	var out := Vector4.ZERO
	for k in 4:
		var i := chief(k)
		if i >= 0 and absf(cut_at[i].x) > 0.02:
			out[k] = signf(cut_at[i].x)
		elif k < 2 and bulk(puffed(k)) > 0.02:
			out[k] = 1.0 if puffed(k) == RIGHT else -1.0
	if out.z == 0.0 and nose.z + nose.w > 0.0:
		out.z = 1.0 if nose.z >= nose.w else -1.0
	return out


## O que o médico vê em cada ponto do mapa antigo: o lugar do pior corte dali.
func spots() -> Array[String]:
	return [danger(chief(0)), danger(chief(1)), "", ""]


## O corte está num lugar que o médico teme? "palpebra", "nervo" ou nada.
func danger(i: int) -> String:
	if i < 0 or not has_cut(i):
		return ""
	var x := absf(cut_at[i].x)
	var y := cut_at[i].y
	match int(cut_body[i].z):
		BROW:
			if y < 0.27:
				return "palpebra"
			return "nervo" if x < 0.27 else ""
		UNDER, CHEEK:
			return "nervo" if x < 0.46 and y < -0.10 else ""
	return ""


## O lugar, para a narração e para o médico. `flank` é o lado do atleta.
static func place_name(part: int, flank: int, lid := false) -> String:
	var right := flank >= 0
	match part:
		BROW:
			if lid:
				return "na pálpebra direita" if right else "na pálpebra esquerda"
			return "no supercílio direito" if right else "no supercílio esquerdo"
		UNDER: return "embaixo do olho direito" if right else "embaixo do olho esquerdo"
		CHEEK: return "na maçã direita do rosto" if right else "na maçã esquerda do rosto"
		JAW: return "no lado direito do queixo" if right else "no lado esquerdo do queixo"
		FOREHEAD: return "na testa"
		NOSE: return "no osso do nariz"
		MOUTH: return "no lábio"
	return "no queixo"


## Nomes curtos dos pontos, para o relatório de depois da luta.
const LABEL: Array[String] = ["supercilio", "embaixo_do_olho", "maca", "mandibula", "testa", "nariz", "labio", "queixo"]


## O que ele leva para casa: cortes com lado, tamanho e pontos, nariz, olhos e semanas sem contato. `blows` é a pancada
## acumulada na cabeça (0 a 1) e `downs` as quedas.
func report(blows: float, downs := 0, hand := 0) -> Dictionary:
	var cuts := []
	var weeks := 0
	for i in CUTS:
		if not has_cut(i) or cut_now[i].x < 0.12:
			continue
		var deep := cut_now[i].x
		var cm := snappedf(cut_at[i].w, 0.1)
		var stitches := ceili(cm * lerpf(1.8, 3.2, deep)) if deep >= 0.22 and cm >= 0.8 else 0
		var part := int(cut_body[i].z)
		cuts.append({"site": "palpebra" if part == BROW and cut_at[i].y < 0.27 else LABEL[part],
			"side": int(signf(cut_at[i].x)) if part < FOREHEAD else 0, "cm": cm, "stitches": stitches})
		weeks = maxi(weeks, 0 if stitches == 0 else (4 if stitches < 7 else 6))
	if mouth.y > 0.35:
		cuts.append({"site": "labio", "side": 0, "cm": snappedf(0.5 + mouth.y, 0.1), "stitches": ceili(3.0 * mouth.y)})
		weeks = maxi(weeks, 2)
	if nose.y > 0.0:
		weeks = maxi(weeks, 6)
	var closed := [shut(RIGHT, 1.0), shut(LEFT, 1.0)]
	if maxf(closed[0], closed[1]) > 0.5:
		weeks = maxi(weeks, 3)
	if hand != 0:
		weeks = maxi(weeks, 8)
	weeks = maxi(weeks, 4 + 4 * mini(2, downs) if downs > 0 else (1 if blows > 0.25 else 0))
	return {"cuts": cuts, "nose": nose.y > 0.0, "hand": hand, "eyes": [snappedf(closed[0], 0.01), snappedf(closed[1], 0.01)],
		"head": snappedf(clampf(blows, 0.0, 1.0), 0.01), "weeks": weeks}


# --- A tela -------------------------------------------------------------------------------

## Cópia barata do estado inteiro, para o lance, a fita da reprise e a tela.
func sheet() -> Array:
	return [cut_at.duplicate(), cut_now.duplicate(), cut_past.duplicate(), cut_kind.duplicate(), cut_body.duplicate(),
		swell.duplicate(), edema.duplicate(), bruise.duplicate(), ripe.duplicate(), raw.duplicate(), grease.duplicate(),
		limbs.duplicate(), stain.duplicate(), lids, eyes, nose, nose_past, nose_body, mouth]


func read(page: Array) -> void:
	if page.size() < 19:
		clear()
		return
	cut_at = page[0].duplicate()
	cut_now = page[1].duplicate()
	cut_past = page[2].duplicate()
	cut_kind = page[3].duplicate()
	cut_body = page[4].duplicate()
	swell = page[5].duplicate()
	edema = page[6].duplicate()
	bruise = page[7].duplicate()
	ripe = page[8].duplicate()
	raw = page[9].duplicate()
	grease = page[10].duplicate()
	limbs = page[11].duplicate()
	stain = page[12].duplicate()
	lids = page[13]
	eyes = page[14]
	nose = page[15]
	nose_past = page[16]
	nose_body = page[17]
	mouth = page[18]
	_lids()
	_tell()


## Outra cópia viva, para quem só quer ver como ficaria ou mexer sem estragar a que está guardada.
func twin() -> RefCounted:
	var out: RefCounted = get_script().new(sport, 0, ounces)
	out.read(sheet())
	out.thin = thin
	out.puffy = puffy
	return out


## Rosto limpo, sem nada para desenhar?
func clean() -> bool:
	for i in CUTS:
		if has_cut(i):
			return false
	for r in 3:
		if swell[r] != Vector4.ZERO or bruise[r] != Vector4.ZERO:
			return false
	return nose == Vector4.ZERO and mouth == Vector2.ZERO and limbs[0] == Vector4.ZERO and limbs[1] == Vector4.ZERO


# --- Luta assistida -----------------------------------------------------------------------

## Monta o rosto a partir de um lance da simulação. Quem manda nos números é ela (ponto, profundidade, sangue e inchaço); daqui
## saem o lado, o lugar exato, o tamanho e a direção, que a simulação não tem. Serve também para a fita guardada na carreira,
## que traz só parte dos campos. `hand` é o membro de quem bateu.
func follow(b: Dictionary, i: int, hand: float) -> Dictionary:
	var out := {}
	var kind := String(b.get("k", b.get("gk", "")))
	var mine: bool = b.get("type", "") in ["golpe", "gnp"] and 1 - int(b.get("side", i)) == i
	var zone := String(b.get("z", "head"))
	var site := -1
	if mine and bool(b.get("hit", false)):
		if zone == "head":
			site = clampi(int(b.get("contact_site", -1)), -1, 3)
			var spot: Variant = b.get("spot")
			var known := Vector2(float(spot[0]), float(spot[1])) if spot is Array and spot.size() == 2 else Vector2.INF
			out = strike(kind, float(b.get("dmg", 0.3)), float(b.get("quality", 0.7)), hand, b.get("type") == "gnp", 0.0, 0.0, maxi(0, site) if site >= 0 or not b.has("marks") else 1, known)
		else:
			var stance := int((b.get("stances", [0, 0]) as Array)[i])
			bruise_body(zone, kind, float(b.get("dmg", 0.3)), float(b.get("quality", 0.7)), hand, 1.0 if stance == 1 else -1.0)
	elif mine and b.get("def", "") in ["block", "cover", "parry", "check"] and zone != "legs":
		guarded(kind, 0.5, hand)
	elif b.get("type", "") == "lesao" and b.get("k", "") == "nariz" and int(b.get("side", -1)) == i and nose.y <= 0.0:
		_break_nose(1.1, 1.0 if nose_body.x >= nose_body.y else -1.0)
	_agree(b, i, site, out)
	return out


## Assume o machucado que o motor já tem em números: quem pegou o controle no meio da luta, ou o round jogado que vem depois de
## rounds simulados.
func adopt(st: Dictionary, i: int) -> void:
	var face := FightDamage.pack_marks(st.marks)
	_agree({"sites": [st.sites, st.sites], "flows": [st.flows, st.flows], "marks": [face, face],
		"swell": [float(st.swell) + 0.5 * float(st.get("edema", 0.0)), float(st.swell) + 0.5 * float(st.get("edema", 0.0))]}, i, -1, {})


func _agree(b: Dictionary, i: int, site: int, out: Dictionary) -> void:
	var scale := float(DEPTH[sport])
	if b.has("sites"):
		for k in 4:
			var flow := float(b.flows[i][k]) if b.has("flows") else float(b.bleed[i]) * float(int(b.source[i]) == k)
			_settle(k, float(b.sites[i][k]) / scale, flow, out if k == site else {})
	elif b.has("cut"):
		# A fita curta só guardou o total: vai para o ponto do golpe, ou para o pior corte que já existe.
		var known := 0.0
		for k in 4:
			known += _depth_at(k)
		var total := float(b.cut[i]) / scale
		if total > known + 0.05 or total > 0.05 and known <= 0.0:
			var k := site if site >= 0 else absi(hash([int(b.get("actor", 0)) + i, "ponto"])) % 2
			_settle(k, maxf(_depth_at(k), (total - known) * 0.8), float(b.get("bleed", [0.0, 0.0])[i]), out)
	if b.has("marks"):
		var marks := FightDamage.unpack_marks(int(b.marks[i]))
		var sides := old_sides()
		for k in 4:
			var part: int = [BROW, CHEEK, NOSE, MOUTH][k]
			var side := LEFT if sides[k] < 0.0 or sides[k] == 0.0 and absi(hash([i, k, "lado"])) % 2 == 1 else RIGHT
			var row := row_of(part, side)
			bruise[row] = _with(bruise[row], part % 4, maxf(bruise[row][part % 4], marks[k]))
	if b.has("swell"):
		_fit_swell(new_puff(float(b.swell[i]), sport), i)
	_lids()
	_tell()


func _depth_at(k: int) -> float:
	if k == 2:
		return maxf(0.0, maxf(nose_body.x, nose_body.y))
	if k == 3:
		return mouth.y
	var deep := 0.0
	for i in CUTS:
		if has_cut(i) and OLD[int(cut_body[i].z)] == k:
			deep += cut_now[i].x
	return deep


## Faz o ponto `k` do mapa antigo mostrar a profundidade e o sangue da simulação.
func _settle(k: int, deep: float, flow: float, out: Dictionary) -> void:
	if deep <= 0.02:
		return
	if k == 2:
		# Na simulação o "corte" do nariz é quase sempre sangue: a narina do lado da mão corre primeiro.
		var right: bool = float(out.get("flank", 1 if nose_body.x >= nose_body.y else -1)) > 0.0
		if deep > maxf(nose_body.x, nose_body.y) + 0.01:
			nose_body.x = maxf(nose_body.x, minf(1.0, deep * (1.0 if right else 0.45)))
			nose_body.y = maxf(nose_body.y, minf(1.0, deep * (0.45 if right else 1.0)))
		if deep > 0.92 and nose.y <= 0.0:
			nose.y = 1.0
			nose.x = -0.45 if right else 0.45
		var want := clampf(flow / 1.0, 0.0, 1.0)
		var have := maxf(0.01, nose_body.x + nose_body.y)
		nose_body.z = clampf(1.0 - 1.6 * want / have, 0.0, 1.0)
		return
	if k == 3:
		mouth.y = maxf(mouth.y, minf(1.0, deep))
		mouth.x = maxf(mouth.x, minf(0.8, flow))
		return
	var i := int(out.get("cut", -1))
	if i < 0 or OLD[int(cut_body[i].z)] != k:
		i = chief(k)
	var known := _depth_at(k)
	if i < 0 or known < 0.02:
		var part: int = int(out.get("part", -1))
		var flank := float(out.get("flank", 0))
		if part < 0 or OLD[part] != k:
			part = (BROW if _rng.randf() < 0.88 else FOREHEAD) if k == 0 else (UNDER if _rng.randf() < 0.5 else CHEEK)
		if flank == 0.0:
			flank = 1.0 if _rng.randf() < 0.5 else -1.0
		var spot: Vector2 = out.get("spot", Vector2.ZERO)
		if not out.has("spot") or OLD[part] != k:
			spot = _place(part, flank)
		var how := String(out.get("family", "arco"))
		i = _open(part, RIGHT if flank > 0.0 else LEFT, spot, minf(1.0, deep), SLICED if how.begins_with("cotovelo") else TORN, how)
		out["cut"] = i
		out["opened"] = true
	elif deep > known + 0.01:
		# A simulação somou outro corte no mesmo ponto: este alarga e desce.
		var now := cut_now[i]
		now.x = minf(1.0, now.x + (deep - known) * 0.8)
		now.y = minf(1.0, now.y + (deep - known) * 0.6)
		cut_now[i] = now
		cut_at[i] = _with(cut_at[i], 3, minf(4.6, cut_at[i].w + (deep - known) * 1.6))
	var total := 0.0
	for j in CUTS:
		if has_cut(j) and OLD[int(cut_body[j].z)] == k:
			total += supply(j)
	for j in CUTS:
		if has_cut(j) and OLD[int(cut_body[j].z)] == k:
			cut_body[j] = _with(cut_body[j], 0, clampf(1.0 - flow / maxf(0.01, total), 0.0, 1.0))


## Leva o volume do pior olho para onde a simulação diz que está.
func _fit_swell(goal: float, i: int) -> void:
	var side := RIGHT if bulk(RIGHT) >= bulk(LEFT) else LEFT
	if bulk(side) < 0.01:
		if goal < 0.02:
			return
		side = absi(hash([i, "incha"])) % 2
		swell[side] = Vector4(0.05, 0.08, 0.04, 0.0)
	for n in 4:
		var now := bulk(side)
		if absf(now - goal) < 0.01:
			break
		var k := clampf(goal / maxf(0.01, now), 0.4, 2.2)
		for r: int in ([side] if k > 1.0 else [RIGHT, LEFT]):
			swell[r] = Vector4(minf(0.98, swell[r].x * k), minf(0.98, swell[r].y * k), minf(0.98, swell[r].z * k), swell[r].w)
	edema[RIGHT] *= 0.6
	edema[LEFT] *= 0.6


# --- O arquivo ----------------------------------------------------------------------------

const PAGE := 1
const ROW_BYTES := 16
const SKIN_BYTES := 104


static func _b(value: float, top := 1.0) -> int:
	return clampi(roundi(value / top * 255.0), 0, 255)


static func _sb(value: float, top: float) -> int:
	return clampi(roundi((value / top * 0.5 + 0.5) * 254.0), 0, 254)


static func _f(byte: int, top := 1.0) -> float:
	return byte / 255.0 * top


static func _sf(byte: int, top: float) -> float:
	return (byte / 254.0 - 0.5) * 2.0 * top


## O rosto em uns 130 bytes, para a carreira recarregada no meio da luta ser a mesma luta.
func freeze() -> PackedByteArray:
	var out := PackedByteArray([PAGE, 0])
	for i in CUTS:
		if not has_cut(i):
			continue
		out[1] += 1
		var at := cut_at[i]
		var now := cut_now[i]
		var past := cut_past[i]
		var body := cut_body[i]
		out.append_array([_sb(at.x, 1.2), _sb(at.y, 1.2), _sb(at.z, 3.2), _b(at.w, 5.0), _b(now.x), _b(now.y), _b(now.z), _b(now.w, 2550.0),
			_b(past.x), _b(past.y), _b(past.z), _b(body.x), _b(body.y), int(body.z), cut_kind[i], 0])
	for list: PackedVector4Array in [swell, edema, bruise, ripe, raw, grease, limbs, stain]:
		for v: Vector4 in list:
			out.append_array([_b(v.x), _b(v.y), _b(v.z), _b(v.w)])
	out.append_array([_b(eyes.x), _b(eyes.y), _sb(nose.x, 1.0), _b(nose.y), _b(nose.z), _b(nose.w), _b(nose_past.x), _b(nose_past.y), _b(nose_past.z), _b(nose_past.w),
		_b(nose_body.x), _b(nose_body.y), _b(nose_body.z), _b(nose_body.w), _b(mouth.x), _b(mouth.y)])
	return out


static func valid(page: Variant) -> bool:
	if not page is PackedByteArray or page.size() < 2 or page[0] != PAGE or page[1] > CUTS or page.size() != 2 + page[1] * ROW_BYTES + SKIN_BYTES:
		return false
	for n in page[1]:
		if page[2 + n * ROW_BYTES + 13] > CHIN or page[2 + n * ROW_BYTES + 14] > GRAZED:
			return false
	return true


func thaw(page: PackedByteArray) -> void:
	clear()
	if not valid(page):
		return
	var at := 2
	for i in page[1]:
		cut_at[i] = Vector4(_sf(page[at], 1.2), _sf(page[at + 1], 1.2), _sf(page[at + 2], 3.2), maxf(0.4, _f(page[at + 3], 5.0)))
		cut_now[i] = Vector4(_f(page[at + 4]), _f(page[at + 5]), _f(page[at + 6]), _f(page[at + 7], 2550.0))
		cut_body[i] = Vector4(_f(page[at + 11]), _f(page[at + 12]), float(page[at + 13]), 0.0)
		cut_past[i] = Vector4(_f(page[at + 8]), _f(page[at + 9]), _f(page[at + 10]), 0.0)
		cut_kind[i] = page[at + 14]
		at += ROW_BYTES
	for list: PackedVector4Array in [swell, edema, bruise, ripe, raw, grease, limbs, stain]:
		for r in list.size():
			list[r] = Vector4(_f(page[at]), _f(page[at + 1]), _f(page[at + 2]), _f(page[at + 3]))
			at += 4
	eyes = Vector2(_f(page[at]), _f(page[at + 1]))
	nose = Vector4(_sf(page[at + 2], 1.0), _f(page[at + 3]), _f(page[at + 4]), _f(page[at + 5]))
	nose_past = Vector4(_f(page[at + 6]), _f(page[at + 7]), _f(page[at + 8]), _f(page[at + 9]))
	nose_body = Vector4(_f(page[at + 10]), _f(page[at + 11]), _f(page[at + 12]), _f(page[at + 13]))
	mouth = Vector2(_f(page[at + 14]), _f(page[at + 15]))
	_lids()
	_tell()
