class_name FightTape
extends RefCounted
## A fita da luta, para o replay e os melhores momentos da pausa. O palco entrega cada quadro que grava; aqui ele
## ganha um lugar num relógio sem buracos (entrada, intervalo e anúncio ficam de fora) e a fita guarda os últimos
## `reach` segundos. Os lances grandes ficam em `plays`, e os rolos deles atravessam a luta inteira.
##
## Um quadro solto ocupa uns 50 KB. Por isso só os últimos segundos ficam abertos (são os mesmos da gravação do
## palco); os outros viram bytes, um por quadro gravado, e cada rolo cheio é comprimido: pouco mais de 1 KB por quadro.
## Quem toca é `replay_deck.gd`, que pede os dois quadros em volta de um instante com `pair`.

const Reel := preload("res://scripts/systems/fight_reel.gd")
## Segundos de luta antes e depois do contato em cada lance guardado.
const LEAD := 1.7
const TAIL := 1.5
## Lances guardados na luta inteira, e quanto o lance precisa valer (um golpe limpo passa, um de raspão não).
const MOST := 10
const WORTH := 1.9
## Pausa maior que isto entre dois quadros é outro trecho da luta: a imagem corta, não mistura.
const SPLICE := 0.3
## Segundos que ficam abertos: o bastante para fechar um lance sem reler nada.
const FRESH := 4.0
## Quadros por rolo.
const ROLL := 30


## Um pedaço fechado da fita.
class Roll:
	extends RefCounted
	var reels := PackedFloat64Array()
	var ends := PackedInt32Array()
	var size := 0
	var data := PackedByteArray()
	var packed := false

	func first() -> float:
		return reels[0]

	func last() -> float:
		return reels[-1]


var reach := 300.0 if AppSettings.only_3d() else 120.0
## [round, relógio] de quem mostra a luta sem o placar da transmissão.
var bell := Callable()
## Os quadros abertos, os mais novos.
var frames: Array = []
var _rolls: Array[Roll] = []
## Onde a fita corrida começa. Antes disso só há rolos de lances guardados.
var _start := 0.0
## {at, start, finish, score, beat, round, sounds}
var plays: Array[Dictionary] = []
## {at, key, db, beat}
var sounds: Array = []
## Lances da fita inteira, grandes ou não: [instante, peso, lance]. São as marcas da barra.
var marks: Array = []
var _clock := 0.0
var _last := -1.0
var _seen := {}
var _waiting := false
var _due: Array = []


func clear() -> void:
	frames.clear()
	_rolls.clear()
	rest()
	_start = 0.0
	plays.clear()
	sounds.clear()
	marks.clear()
	_due.clear()
	_clock = 0.0
	_last = -1.0
	_seen = {}
	_waiting = false


func first() -> float:
	return _start


func last() -> float:
	return float(frames[-1].reel) if not frames.is_empty() else 0.0


func length() -> float:
	return last() - first()


func push(stage: FightStage2D, fr: Dictionary) -> void:
	if stage._between or stage.holding() or stage._ann >= 0.0 or stage._walk_on() or stage._loc_on():
		return
	var at := float(fr.at)
	var gap := at - _last if _last >= 0.0 else 0.0
	# No boxe cada round tem um palco novo, com o relógio do zero: volta no tempo também é corte.
	fr["splice"] = _last < 0.0 or gap > SPLICE or gap < 0.0
	_clock += 0.001 if fr.splice else maxf(0.001, gap)
	_last = at
	fr["reel"] = _clock
	fr["st"] = stage.st.duplicate()
	fr["over"] = stage._ended
	fr["bell"] = bell.call() if stage.bug.is_empty() and bell.is_valid() else [int(stage.bug.get("r", 0)), String(stage.bug.get("clock", ""))]
	frames.append(fr)
	_watch(stage)
	while not _due.is_empty() and _clock >= float(_due[0][0]) + TAIL:
		_keep(_due.pop_front())
	# Um quadro novo entra, um velho fecha: o custo fica espalhado. O laço cobre a troca de ritmo da gravação.
	for i in 2:
		if frames.size() > 2 and float(frames[0].reel) < _clock - FRESH:
			_store(frames.pop_front())


func _store(fr: Dictionary) -> void:
	if _rolls.is_empty() or _rolls[-1].packed:
		_rolls.append(Roll.new())
	var roll := _rolls[-1]
	roll.reels.append(float(fr.reel))
	roll.data.append_array(var_to_bytes(fr))
	roll.ends.append(roll.data.size())
	if roll.reels.size() < ROLL:
		return
	roll.size = roll.data.size()
	roll.data = roll.data.compress(FileAccess.COMPRESSION_ZSTD)
	roll.packed = true
	_trim()


## Joga fora o que passou do alcance e não pertence a nenhum lance guardado.
func _trim() -> void:
	var edge := _clock - reach
	if _rolls[0].last() >= edge:
		return
	var old := 0
	while old < _rolls.size() - 1 and _rolls[old].last() < edge:
		old += 1
	_start = _rolls[old].first()
	for i in range(old - 1, -1, -1):
		var roll := _rolls[i]
		if not plays.any(func(p: Dictionary) -> bool: return float(p.start) <= roll.last() and float(p.finish) >= roll.first()):
			_rolls.remove_at(i)
	while not marks.is_empty() and float(marks[0][0]) < _start:
		marks.pop_front()
	while not sounds.is_empty() and float(sounds[0].at) < _start:
		sounds.pop_front()


## Bytes que os rolos fechados ocupam.
func weight() -> int:
	var sum := 0
	for roll: Roll in _rolls:
		sum += roll.data.size()
	return sum


## O som que tocou ao vivo volta na reprise, no quadro dele.
func hear(key: String, db: float, beat: Dictionary) -> void:
	if not frames.is_empty():
		sounds.append({"at": _clock, "key": key, "db": db, "beat": beat})


## O golpe entra na fita no instante em que encosta; a queda e o chão, no meio do movimento.
func _watch(stage: FightStage2D) -> void:
	var act := stage._act
	if act.is_empty() or not act.has("b"):
		return
	if not is_same(act, _seen):
		_seen = act
		_waiting = true
	if not _waiting:
		return
	var b: Dictionary = act.b
	var type := String(b.get("type", ""))
	if type in ["golpe", "gnp"]:
		if bool(act.get("hit", false)):
			_waiting = false
			_mark(b, _clock)
	elif type in ["kd", "balanca"]:
		_waiting = false
		_mark(b, _clock)
	elif type in ["queda", "fin", "escapa", "raspa", "passa", "mat_return", "segura_chute"]:
		if float(act.get("p", 0.0)) >= 0.38:
			_waiting = false
			_mark(b, _clock)


static func worth(b: Dictionary) -> float:
	var data := {"lock": false, "ok": false, "hit": false, "dmg": 0.0, "quality": 0.0}
	data.merge(b, true)
	var score := Reel._weight(String(data.get("type", "")), data)
	if data.type == "golpe" and not data.hit:
		score += 2.4 * float(data.get("chk", 0.0))
	elif data.type == "queda" and not data.ok and data.has("how"):
		score += 1.9 if data.how in ["sprawl", "whizzer"] else 1.4
	return score


func _mark(b: Dictionary, at: float) -> void:
	if int(b.get("side", -1)) not in [0, 1]:
		return
	var score := worth(b)
	if score < 1.2:
		return
	if not marks.is_empty() and at - float(marks[-1][0]) < 0.68:
		# O golpe e o knockdown que vieram juntos são um lance só, no instante do golpe.
		var was: Array = marks[-1]
		if score <= float(was[1]):
			return
		if String(b.type) in ["kd", "balanca"] and String(was[2].type) in ["golpe", "gnp"]:
			at = float(was[0])
		marks.pop_back()
		_due = _due.filter(func(d: Array) -> bool: return not is_same(d, was))
	var mark := [at, score, b]
	marks.append(mark)
	if score >= WORTH:
		_due.append(mark)


func _keep(mark: Array) -> void:
	var at := float(mark[0])
	var score := float(mark[1])
	if plays.size() >= MOST and score <= float(_least().score):
		return
	for p: Dictionary in plays:
		if absf(float(p.at) - at) < LEAD and float(p.score) >= score:
			return
	var window := _span(at - LEAD, at + TAIL, at)
	if window.size() < 8:
		return
	plays = plays.filter(func(p: Dictionary) -> bool: return absf(float(p.at) - at) >= LEAD)
	var from := float(window[0].reel)
	var to := float(window[-1].reel)
	plays.append({"at": at, "start": from, "finish": to, "score": score, "beat": mark[2], "round": int(window[-1].bell[0]),
		"sounds": sounds.filter(func(s: Dictionary) -> bool: return float(s.at) >= from and float(s.at) <= to)})
	if plays.size() > MOST:
		plays.erase(_least())
	plays.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)


func _least() -> Dictionary:
	var low: Dictionary = plays[0]
	for p: Dictionary in plays:
		if float(p.score) < float(low.score):
			low = p
	return low


## Os quadros entre dois instantes, sem atravessar um corte da gravação.
func _span(from: float, to: float, at: float) -> Array:
	var out: Array = []
	for i in range(find(frames, from), frames.size()):
		var fr: Dictionary = frames[i]
		if float(fr.reel) > to:
			break
		if fr.splice and not out.is_empty():
			if float(fr.reel) > at:
				break
			out.clear()
		out.append(fr)
	return out


## Fecha os lances que ainda esperavam a reação: a pausa pode vir logo depois do golpe.
func settle() -> void:
	for mark: Array in _due:
		_keep(mark)
	_due.clear()


# --- Leitura -------------------------------------------------------------------------------------------

## O último rolo aberto e os quadros lidos dele há pouco: [instante, quadro].
var _open: Roll
var _raw := PackedByteArray()
var _read: Array = []
var _harm := [[], []]


## Os dois quadros em volta de `at`: o que já passou e o que vem. No corte da gravação os dois são o mesmo.
func pair(at: float) -> Array:
	var r := _find_roll(at)
	var b: Dictionary
	var a: Dictionary
	if r < _rolls.size():
		var roll := _rolls[r]
		var i := roll.reels.bsearch(at)
		b = _fetch(roll, i)
		if not b.splice:
			if i > 0:
				a = _fetch(roll, i - 1)
			elif r > 0:
				a = _fetch(_rolls[r - 1], _rolls[r - 1].reels.size() - 1)
	else:
		var i := clampi(find(frames, at), 0, frames.size() - 1)
		b = frames[i]
		if not b.splice:
			if i > 0:
				a = frames[i - 1]
			elif r > 0:
				a = _fetch(_rolls[r - 1], _rolls[r - 1].reels.size() - 1)
	return [b if a.is_empty() else a, b]


## O primeiro rolo que alcança `at`. Fora deles, o quadro está entre os abertos.
func _find_roll(at: float) -> int:
	var low := 0
	var high := _rolls.size()
	while low < high:
		var mid := (low + high) >> 1
		if _rolls[mid].last() < at:
			low = mid + 1
		else:
			high = mid
	return low


func _fetch(roll: Roll, i: int) -> Dictionary:
	var reel := roll.reels[i]
	for was: Array in _read:
		if was[0] == reel:
			return was[1]
	if _open != roll:
		_open = roll
		_raw = roll.data.decompress(roll.size, FileAccess.COMPRESSION_ZSTD) if roll.packed else roll.data
	var from := roll.ends[i - 1] if i > 0 else 0
	var fr: Dictionary = bytes_to_var(_raw.slice(from, roll.ends[i]))
	# A página do rosto machucado vira textura quando muda. Lida de novo ela é outra lista com o mesmo conteúdo:
	# volta a mesma de antes, e a textura só é refeita quando o machucado mudou.
	for k in 2:
		var hurt: Array = fr.damage[k]
		if hurt[-1] == _harm[k]:
			hurt[-1] = _harm[k]
		else:
			_harm[k] = hurt[-1]
	_read.append([reel, fr])
	if _read.size() > 6:
		_read.pop_front()
	return fr


## Solta o que a leitura abriu.
func rest() -> void:
	_open = null
	_raw = PackedByteArray()
	_read = []
	_harm = [[], []]


## O primeiro quadro em `at` ou depois dele.
static func find(list: Array, at: float) -> int:
	var low := 0
	var high := list.size()
	while low < high:
		var mid := (low + high) >> 1
		if float(list[mid].reel) < at:
			low = mid + 1
		else:
			high = mid
	return low
