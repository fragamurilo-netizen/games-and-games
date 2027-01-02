extends RefCounted
## O humor da arquibancada ao longo da luta. Troca boa esquenta a casa e ela comemora; luta parada esfria, e depois de um
## tempo vêm a vaia e o assobio, cada vez mais altos, até alguém agir. Um susto (cambaleio, finalização encaixada, chute
## que passa raspando) agita na hora. O fim do round e a leitura do resultado respondem pelo que a luta entregou.
## Só som e imagem: não muda a luta nem gasta sorteio da carreira.

## Segundos parados até a primeira vaia, em pé e com um amarrando o outro.
const PATIENCE := 32.0
const PATIENCE_TIED := 26.0
## Quanto vale um lance. Abaixo de STIR ele não interrompe o tédio sozinho.
const STIR := 1.0
const WORTH := {"kd": 6.0, "balanca": 2.5, "aperta": 1.3, "raspa": 1.6, "mat_return": 1.5, "escapa": 1.4, "passa": 0.8, "segura_chute": 0.7, "levanta": 0.5, "pega_pescoco": 0.8}
## Pontos de ação por minuto: abaixo de DULL a casa vaia o round, acima de GREAT ela se levanta.
const DULL := 3.6
const GREAT := 9.0
## Ação recente que levanta a casa no meio do round.
const STAND := 4.0

var st
## Ação recente, que esfria sozinha; segundos de tédio; quantas vaias seguidas já saíram.
var heat := 0.0
var bored := 0.0
var boos := 0
var _next := 0.0
var _run := 0
var _cheer := 0.0
var _gasp := 0.0
var _hurt := [0.0, 0.0]
## Ação e duração do round que corre, e as notas dos que já acabaram.
var _sum := 0.0
var _clock := 0.0
var _closed := true
var notes: Array[float] = []
## O que a casa fez, para a prova e a afinação.
var told := {}


func _init(stage) -> void:
	st = stage
	st.event_shown.connect(saw)


## De 0 a 1, o quanto a casa está de saco cheio.
func sour() -> float:
	return smoothstep(0.6, 1.3, bored / _patience())


## De 0 a 1, o quanto a luta está boa agora.
func warmth() -> float:
	return smoothstep(1.0, 5.0, heat)


## O nível do burburinho: a empolgação do lance, sem cair enquanto a troca é boa, e murcho quando a luta para.
func level(hype: float) -> float:
	return maxf(0.16 + 0.84 * hype, 0.16 + 0.50 * warmth()) - 0.07 * sour()


static func worth(b: Dictionary) -> float:
	var type := String(b.get("type", ""))
	var hit := bool(b.get("hit", type == "gnp"))
	match type:
		"golpe", "gnp":
			if not hit:
				return 0.06
			return 0.22 + 1.1 * float(b.get("dmg", 0.3)) * (0.8 if type == "gnp" else 1.0)
		"queda":
			return 1.8 if bool(b.get("ok", false)) else 0.5
		"fin":
			return 2.4 if bool(b.get("lock", false)) else 1.1
		"levanta", "solta":
			if bool(b.get("referee", false)):
				return 0.0
	return float(WORTH.get(type, 0.0))


func saw(b: Dictionary) -> void:
	var type := String(b.get("type", ""))
	if type == "round":
		_open()
		return
	if _closed:
		return
	var w := worth(b)
	heat += w
	_sum += w
	# Um lance grande acaba com o tédio. Golpe solto só desconta um pouco.
	var was := boos
	bored = 0.0 if w >= STIR else maxf(0.0, bored - 14.0 * w)
	if bored <= 0.0:
		boos = 0
	if w < 0.01 or not _live():
		return
	var side := clampi(int(b.get("side", 0)), 0, 1)
	if was > 0 and w >= STIR and type != "kd":
		# Enfim alguém agiu: a casa responde com alívio.
		_tell("alivio", "grito", -8.0)
	elif type == "fin" and bool(b.get("lock", false)) or type == "aperta":
		_gasps("encaixe", -7.0)
	elif type == "escapa" and heat > 3.0:
		_tell("escapou", "aplauso", -9.0)
	elif type in ["golpe", "gnp"] and w > 0.85 and ours(side):
		# A casa grita cada golpe bom do atleta dela.
		if _cheer < 7.0:
			_cheer = maxf(_cheer, 10.0)
			_tell("da_casa", "grito", -11.0)
	elif type == "golpe" and not bool(b.get("hit", false)) and _big(String(b.get("k", ""))) and int(hash(st._act_n + side)) % 5 < 2:
		_gasps("raspando", -12.0)


func _big(k: String) -> bool:
	return k in st.SPIN_KICKS or k in ["chute_alto", "overhand", "joelhada_voadora", "cotovelada_giratoria"]


## O atleta da casa contra alguém de fora.
func ours(i: int) -> bool:
	var home: String = st.house_nation()
	return home != "" and st._nat(i) == home and st._nat(1 - i) != home


func _open() -> void:
	if not _closed:
		_close()
	_closed = false
	_sum = 0.0
	_clock = 0.0
	heat = 0.0
	bored = 0.0
	boos = 0


func _close() -> void:
	_closed = true
	if _clock >= 20.0:
		notes.append(_sum / _clock * 60.0)


func _patience() -> float:
	return PATIENCE if String(st.st.get("pos", "solto")) == "solto" else PATIENCE_TIED


func _live() -> bool:
	return not (_closed or st._ended or st._between or st.in_replay() or st.time_scale > 1.5 or bool(st._act.get("intro", false)))


func tick(delta: float) -> void:
	_cheer = maxf(0.0, _cheer - delta)
	_gasp = maxf(0.0, _gasp - delta)
	if not _live():
		return
	_clock += delta
	heat *= exp(-delta / 11.0)
	_shaken()
	bored += delta * (1.0 - 0.85 * warmth())
	if heat > STAND and _cheer <= 0.0:
		# Troca franca: a casa vem junto, e de novo se ela continuar.
		_cheer = 11.0
		_tell("troca", "grito", -9.0 + minf(4.0, (heat - STAND) * 1.2))
		st._hype = maxf(st._hype, 0.72)
	_next = maxf(0.0, _next - delta)
	if bored > _patience() and _next <= 0.0:
		# A primeira é um resmungo; se ninguém se mexe, a casa inteira entra.
		_tell("vaia", "vaia", -13.0 + 3.0 * minf(2.0, boos))
		boos += 1
		_run += 1
		# Três vaias e a casa cansa: só volta bem depois, se aquilo continuar.
		_next = 13.0 if _run % 3 != 0 else 70.0


## Alguém acabou de balançar: a casa se levanta. Se quem balançou é o da casa, vem o susto.
func _shaken() -> void:
	for i in 2:
		var now := float(st.rock[i])
		if now > 0.42 and float(_hurt[i]) <= 0.42:
			st._hype = maxf(st._hype, 0.86)
			bored = 0.0
			if ours(i):
				_gasps("susto", -4.0)
			else:
				_tell("balancou", "grito", -5.0)
		_hurt[i] = now


## Fim do round: de pé, palmas ou vaia.
func bell() -> void:
	if _closed:
		return
	_close()
	if notes.is_empty():
		return
	_judge(notes.back(), "round", -12.0)


## A nota da luta inteira.
func note() -> float:
	var sum := 0.0
	for n in notes:
		sum += n
	return sum / maxf(1.0, notes.size())


## Ninguém acabou a luta: a leitura das papeletas ouve o que os rounds valeram.
func verdict() -> void:
	if not notes.is_empty():
		_judge(note(), "resultado", -9.0)


func _judge(n: float, what: String, db: float) -> void:
	if n < DULL:
		_tell(what + "_ruim", "vaia", db + 2.0)
	elif n > GREAT:
		st._hype = maxf(st._hype, 0.92)
		_tell(what + "_bom", "grito", db + 6.0)
		st._crowd_react("aplauso", db + 3.0)
	else:
		_tell(what + "_morno", "aplauso", db)


func _gasps(what: String, db: float) -> void:
	if _gasp <= 0.0:
		_gasp = 3.5
		_tell(what, "uuuh", db)


func _tell(what: String, kind: String, db: float) -> void:
	told[what] = int(told.get(what, 0)) + 1
	st._crowd_react(kind, db)
