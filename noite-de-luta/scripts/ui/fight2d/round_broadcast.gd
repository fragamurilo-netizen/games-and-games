extends FightStage2D
## Transmissão ao vivo. Os cortes compartilham as amostras de pose do palco
## (inclusive dano e árbitro). Nunca chamam o motor de luta de novo.
const Reel := preload("res://scripts/systems/fight_reel.gd")
const LEAD := 1.04
const TAIL := 0.96
const MAX_PICKS := 3
var clips: Array[Dictionary] = []
## Os melhores lances da luta, guardados round a round para a retrospectiva do fim.
const ALBUM := 4
var _album: Array[Dictionary] = []
var _pending: Array[Dictionary] = []
var _start_at := 0.0
var _at_bell := false
var _sounds: Array[Dictionary] = []
var _heard := 0
var _bypass := false
var _recap := false


## Substitui o replay isolado no corner e a montagem antiga sobre os votos.
## O nocaute e a finalização continuam com suas próprias câmeras.
func _highlight(_score: float) -> void:
	pass


func _play_reel() -> void:
	pass


func reset_round() -> void:
	clips.clear()
	_pending.clear()
	_sounds.clear()
	_at_bell = false
	_bypass = false
	_start_at = _rec_clock


func skip() -> void:
	_bypass = true
	clips.clear()
	_pending.clear()
	super.skip()


## Aceitar o controle durante a entrada corta só a cerimônia. O primeiro
## golpe pode já estar na fila e a gravação do round precisa continuar.
func skip_intro() -> void:
	if not holding():
		return
	if coming_out():
		_away = 0.0
		return
	if _intro_p() < 0.0:
		_apply_state(_queue.pop_front(), false)
	else:
		var next := _queue
		_queue = []
		super.skip()
		_queue = next
		_replayed = false
	for i in 2:
		var r: Rig2D = rigs[i]
		r.px = -r.dir * _idle_gap(int(st.dist)) * 0.5
		r.pose = r.stance()
		r.reset_feet()
		_pv[i] = {}
		_raw[i] = {}
	_plan = 1
	_camera(0.0, true)
	_say("ROUND 1", 1.2)
	_sound("sino_round", -6.0, "sino", 0.5)


func _start(b: Dictionary) -> void:
	super._start(b)
	if b.type == "fim_round":
		_at_bell = true
		_collect(true)
		return
	if _bypass or AppSettings.reduce_motion or not is_visible_in_tree() or b.side < 0:
		return
	# Marca a tomada no contato, não na entrada do golpe. No chão,
	# pega a parte central da transição ou da defesa da finalização.
	match b.type:
		"golpe", "gnp", "queda":
			if b.get("hit", b.get("ok", false)) or float(b.get("chk", 0.0)) > 0.5:
				_act["capture_at_hit"] = true
			elif b.type == "queda" and b.has("how"):
				_mark_play(b, 0.36 * float(_act.dur) / time_scale)
		"kd", "balanca", "fin", "escapa", "raspa", "passa", "mat_return", "segura_chute":
			if b.type != "segura_chute" or b.ok:
				_mark_play(b, 0.0 if b.type in ["kd", "balanca"] else 0.38 * float(_act.dur) / time_scale)


func _mark_play(b: Dictionary, offset: float) -> void:
	var score := worth(b)
	var at := _rec_clock + offset
	# O golpe e o abalo/knockdown que vieram juntos formam um só lance.
	for previous: Dictionary in _pending:
		if absf(at - previous.at) < 0.68:
			if previous.score >= score:
				return
			if b.type in ["kd", "balanca"] and previous.beat.type in ["golpe", "gnp"] and previous.beat.side == b.side:
				at = previous.at
			_pending.erase(previous)
			break
	_pending.append({"at": at, "score": score, "beat": b})


func _record(dt: float) -> void:
	super._record(dt)
	if _bypass or _at_bell or AppSettings.reduce_motion:
		return
	if _act.get("capture_at_hit", false) and _act.hit:
		_act.erase("capture_at_hit")
		_mark_play(_act.b, 0.0)
	if not _pending.is_empty():
		_collect(false)


## Apenas janelas completas e sem interseção. Atrasar um pouco a seleção
## permite incluir a reação ou um knockdown da mesma troca. No gongo o
## recorte termina na última pose real, antes da entrada dos técnicos.
func _collect(bell: bool) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		var choice: Dictionary = _pending[i]
		if not bell and _rec_clock < choice.at + TAIL:
			continue
		_pending.remove_at(i)
		if choice.at > _rec_clock:
			continue
		var first := maxf(_start_at, choice.at - LEAD)
		var last := minf(_rec_clock, choice.at + TAIL)
		var replaced := []
		var discard := false
		for item: Dictionary in clips:
			if (first <= item.finish and last >= item.start) or absf(choice.beat.t - item.beat.t) < 4.0:
				if item.score >= choice.score:
					discard = true
					break
				replaced.append(item)
		if discard:
			continue
		var frames := []
		for fr: Dictionary in _hist:
			if fr.at > first and fr.at <= last:
				frames.append(fr)
		if frames.size() < 5 or frames.back().at - frames.front().at < 0.4:
			continue
		for item: Dictionary in replaced:
			clips.erase(item)
		var sounds := _sounds.filter(func(sound: Dictionary) -> bool: return sound.at > first and sound.at <= last)
		choice.merge({"frames":frames, "start":frames.front().at, "finish":frames.back().at, "sounds":sounds})
		clips.append(choice)
		# Mantém só os melhores de cada lado, sem copiar as poses.
		var side := int(choice.beat.side)
		var same := clips.filter(func(it: Dictionary) -> bool: return it.beat.side == side)
		if same.size() > MAX_PICKS:
			same.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
			clips.erase(same.back())


## Quanto do maior lance do round o segundo e o terceiro precisam valer para também passar: round morno mostra um só.
const WORTH := [0.0, 0.42, 0.80]


## Um lance muito acima dos demais sempre entra. Nos demais desempata
## a favor do outro corner e de uma técnica diferente.
func play_round(number: int, speed: int) -> bool:
	if _bypass or not _at_bell or not idle() or clips.is_empty() or not is_visible_in_tree() or AppSettings.reduce_motion:
		return false
	var picks: Array[Dictionary] = []
	var count := [3, 2, 1][speed] as int
	while not clips.is_empty() and picks.size() < count:
		var best := 0
		var high := -1.0
		for i in clips.size():
			var score := float(clips[i].score)
			for selected: Dictionary in picks:
				if selected.beat.side == clips[i].beat.side:
					score *= 0.74
				if selected.beat.type == clips[i].beat.type:
					score *= 0.83
			if score > high:
				high = score
				best = i
		if not picks.is_empty() and high < float(picks[0].score) * float(WORTH[picks.size()]):
			break
		picks.append(clips.pop_at(best))
	for item: Dictionary in clips + picks:
		_keep(item, number)
	clips = picks
	clips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	_recap = false
	_roll(speed, rate(speed), 1)
	return in_replay()


## Monta a fita: cada lance com os seus ângulos, na ordem da luta. O maior de todos recebe `top` (1 acrescenta o
## detalhe e 2 também a volta em torno da imagem parada); os outros passam uma vez. Com a luta acelerada ficam só os
## ângulos principais.
func _roll(speed: int, pace: float, top: int) -> void:
	var best := 0
	for i in clips.size():
		if float(clips[i].score) > float(clips[best].score):
			best = i
	var frames := []
	var wins := []
	var rounds := []
	for i in clips.size():
		var item: Dictionary = clips[i]
		frames.append_array(item.frames)
		var weight := (top if i == best else 0) - speed
		for take: Array in ReplayPlan.angles(item, i, weight, pace, spatial_view):
			wins.append(take)
			rounds.append(int(item.get("round", 0)))
	_heard = 0
	_start_replay(frames, wins, {"reel": true, "rounds": rounds, "snap": _frame(0.0)})
	_caption_t = 0.0


## Qual lance da montagem está no ar. O mesmo lance passa em mais de uma tomada.
func clip_index() -> int:
	return clampi(int(replay_info().get("clip", 0)), 0, maxi(0, clips.size() - 1))


## Quanto do lance no ar já passou, somando todos os ângulos dele (0 a 1).
func clip_progress() -> float:
	var now := replay_take()
	var mine := clip_index()
	var total := 0.0
	var gone := 0.0
	var wins: Array = replay.get("win", [])
	for i in wins.size():
		var take: Array = wins[i]
		if int((take[6] as Dictionary).get("clip", 0)) != mine:
			continue
		var length := float(take[1]) - float(take[0])
		total += length
		if i < now:
			gone += length
		elif i == now:
			gone += clampf(float(replay.t), 0.0, length)
	return gone / maxf(0.01, total)


func _keep(item: Dictionary, number: int) -> void:
	item["round"] = number
	if not _album.has(item):
		_album.append(item)
	if _album.size() > ALBUM:
		_album.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
		_album.resize(ALBUM)


## Os melhores momentos da luta inteira, antes do resultado: até três lances, e o maior deles também de perto.
## Quando a luta acabou antes do gongo, o fim acabou de passar de vários ângulos: aqui entram só os dois lances que
## levaram a ele, uma vez cada.
func play_album(number: int, speed: int) -> bool:
	if _bypass or in_replay() or not is_visible_in_tree() or AppSettings.reduce_motion:
		return false
	_collect(true)
	for item: Dictionary in clips:
		_keep(item, number)
	var list: Array[Dictionary] = _album.duplicate()
	var ended := _replayed and _method in ["KO", "TKO", "FIN"]
	if ended and _ko_at >= 0.0:
		var shown := minf(_ko_hit_at(_ko_at), _ko_at) - 0.7
		list = list.filter(func(it: Dictionary) -> bool:
			return float(it.at) < shown and not (_method == "FIN" and it.beat.type == "fin" and bool(it.beat.get("lock", false))))
	if list.is_empty():
		clips.clear()
		return false
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	clips = list.slice(0, 2 if ended else 3)
	clips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	_recap = true
	_roll(speed, rate(speed), 0 if ended else (2 if marquee() else 1))
	return in_replay()


## Guarda somente contatos ouvidos na janela do palco. O vídeo em câmera
## lenta dispara cada som no quadro original, sem tocar o sino duas vezes.
func _sound(sound: String, db: float, chan: String = "fx", gap: float = 0.06, pitch: float = 0.0) -> bool:
	var heard := super._sound(sound, db, chan, gap, pitch)
	if heard and chan in ["hit", "lona"] and not _at_bell and not _bypass and not in_replay() and is_visible_in_tree():
		while not _sounds.is_empty() and _sounds.front().at < _rec_clock - 3.0:
			_sounds.pop_front()
		_sounds.append({"at":_rec_clock + _record_tick, "key":sound, "db":db, "beat":_audio_beat()})
	return heard


func _play_replay(delta: float) -> void:
	var take := replay_take()
	super._play_replay(delta)
	if not in_replay() or replay.get("pend") == "start":
		return
	var reel: bool = replay.get("reel", false)
	if reel and clips.is_empty() or not reel and not replay.get("finish", false):
		return
	# O golpe que acabou a luta também se ouve na reprise.
	var clip: Dictionary = clips[clip_index()] if reel else {"sounds": _sounds}
	var from := float(replay.win[replay_take()][0])
	if take != replay_take():
		# O detalhe entra no meio do lance: o que veio antes dele não toca de novo.
		_heard = 0
		while _heard < clip.sounds.size() and clip.sounds[_heard].at < from:
			_heard += 1
	while _heard < clip.sounds.size() and clip.sounds[_heard].at <= from + replay.t:
		var hit: Dictionary = clip.sounds[_heard]
		_heard += 1
		if _audible():
			# Quanto mais funda a câmera lenta, mais grave e mais cheio chega o impacto.
			var deep := 1.0 - smoothstep(0.10, 0.50, float(replay_info().get("floor", 1.0)))
			var beat: Dictionary = hit.beat.duplicate()
			beat["slow"] = deep
			Sfx.fight(hit.key, hit.db - 2.0 + 2.5 * deep, 0.0, beat)


static func rate(speed: int) -> float:
	return [0.88, 1.25, 1.65][speed]


func leave_round() -> void:
	if in_replay() and replay.has("snap"):
		_end_replay()
		_wipe = 0.0
	clips.clear()
	_pending.clear()
	_sounds.clear()


## A retrospectiva da luta inteira, e não a reprise do round.
func is_recap() -> bool:
	return _recap


static func label_for(b: Dictionary) -> String:
	return I18n.t(ReplayGraphics.label_for(b))


## Quanto o lance vale na montagem. A defesa que machuca quem chuta e a queda parada com autoridade também são lance.
static func worth(b: Dictionary) -> float:
	var score := Reel._weight(b.type, b)
	if b.type == "golpe" and not b.get("hit", false):
		score += 2.4 * float(b.get("chk", 0.0))
	elif b.type == "queda" and not b.get("ok", false) and b.has("how"):
		score += 1.9 if b.how in ["sprawl", "whizzer"] else 1.4
	return score
