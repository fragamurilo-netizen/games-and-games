class_name BroadcastBooth
extends Node
## A cabine da transmissão (4.46): um narrador e um comentarista com voz gravada, em português, inglês e espanhol.
## É filha do palco e só lê o que ele já mostrou: o lance no quadro do contato, o placar, a reprise e o resultado.
## Não toca no motor, não gasta sorteio da carreira e não grava nada no save.
##
## Quem fala: uma voz por vez. Cada fala tem um peso; a de peso bem maior corta a que está no ar, a de peso parecido
## espera a vez por um instante e, se envelhecer, some. O comentarista entra depois do lance ou quando a luta esfria.
const Voices := preload("res://scripts/ui/fight2d/booth_voices.gd")
const Story := preload("res://scripts/ui/fight2d/booth_story.gd")
## Dupla fictícia, igual em todas as ligas.
const CREW := ["Téo Brandão", "Davi Serrano"]
const HEAD := {"forte": 3, "abalou": 6, "kd": 8, "nocaute": 9, "tko": 9, "tko_medico": 9, "finaliza": 9, "dormiu": 9, "encaixou": 7, "escapou": 7,
	"campeao": 9, "vence": 8, "defende": 8, "empate": 8, "decisao": 8, "fim_round": 7, "aperta": 5, "chute_alto": 4, "giratorio": 4, "contra": 4,
	"serie": 4, "queda": 5, "raspa": 5, "costas": 5, "montada": 5, "dez": 5, "r1": 6, "r2": 6, "r3": 6, "r4": 6, "r5": 6, "rx": 6, "r_ultimo": 6,
	"gnp_forte": 4, "sobreviveu": 6, "entra": 5, "abre_titulo": 5, "abre_principal": 5, "abre": 5, "reprise": 5, "medico": 6, "minuto_final": 6,
	"s_precisa": 4}
const QUIET := 3.0
const REST := {"chao": 19.0, "chao_c": 16.0, "clinch_c": 14.0, "papo": 15.0, "estudo": 20.0}

var stage: FightStage2D
## As ferramentas que andam o palco quadro a quadro desligam: ali `is_processing` é falso com a luta correndo.
var follow := true
## O que está sendo dito, já com o nome no lugar, para a legenda.
var caption := ""
var speaker := 0
var key := ""
## Sem placa de som (provas): o relógio da fala é o tamanho do trecho.
var offline := false
## Relógio de prova, mas com o som saindo (o filme com som da `noite_filme`).
var loud := false
var _opening := false
var _last_hit := {}
var _measured := false
var _left_s := 0.0
## Placar da cabine: [pontos do vermelho, pontos do azul] de cada round.
var card: Array = []
## Último pico da luta para a placa de TV: {key, side, at, n}.
var flash := {}

var _bank: RefCounted
var _player: AudioStreamPlayer
var _parts: Array = []
var _prio := 0
var _wait: Array[Dictionary] = []
var _bags := {}
var _used := {}
var _rng := RandomNumberGenerator.new()
var _now := 0.0
var _idle := 0.0
var _last_name := -1
var _last_blow := {"side": -1, "at": -9.0, "n": 0}
var _round := 0
var _live := false
var _finished := false
var _said := {}
var _walker := -1
var _was_replay := false
var _replays := 0
var _ctrl := [0.0, 0.0]
var _score := [0.0, 0.0]
var _analyst_at := 0.0
var _told := {}
var _down := -1
var _left := -1
var _announced := false
var _muted := false
var _women := false
var _names: Array[String] = ["", ""]
var _bout := {}
## O que a mesa ainda não contou: da luta (`abre_*`) e de cada atleta (`conta_*`).
var _facts: Array = []
var _fact_at := 0.0
var _tales: Array = [[], []]
## O que só se diz uma vez na luta inteira.
var _once := {}
var _opened := false


## `bout`: {title, main, styles: [grupo, grupo], favorite, pair: [chaves da luta], tales: [[chaves do vermelho], [do azul]]} é o
## que a mesa já sabe antes da luta (`brief`, `booth_story.gd`).
static func attach(to: FightStage2D, names: Array, women: bool, bout: Dictionary) -> BroadcastBooth:
	var booth := BroadcastBooth.new()
	booth.name = "Cabine"
	booth.stage = to
	booth._names = [String(names[0]), String(names[1])]
	booth._women = women
	booth._bout = bout
	booth._facts = (bout.get("pair", []) as Array).duplicate() if bout.has("pair") else Story.pair(null, null, bout)
	booth._tales = (bout.get("tales", [[], []]) as Array).duplicate(true)
	to.add_child(booth)
	to.ring_voice.booth = booth
	to.event_shown.connect(booth._on_event)
	to.impact_shown.connect(booth._on_impact)
	return booth


static func modes() -> Array:
	return [["0", I18n.t("Desligada")], ["1", I18n.t("Só voz")], ["2", I18n.t("Voz e legenda")]]


static func pick(key: String) -> void:
	AppSettings.booth = int(key)
	AppSettings.save_settings()


func _init() -> void:
	_rng.randomize()
	_player = AudioStreamPlayer.new()
	_player.bus = &"Locucao"
	add_child(_player)


## Segundos desde um instante da cabine (`flash.at`).
func since(at: float) -> float:
	return _now - at


func talking() -> bool:
	return _prio > 0


## Corta o que está no ar e esquece o que esperava (pular, sair, o locutor da arena falando).
func hush() -> void:
	_player.stop()
	_parts.clear()
	_wait.clear()
	_rest()


func _exit_tree() -> void:
	Sfx.voice_over(false)


func _rest() -> void:
	_prio = 0
	caption = ""
	_idle = 0.0
	Sfx.voice_over(false)


func _on() -> bool:
	if not AppSettings.sound or AppSettings.booth == 0 or stage.archive_clip or not stage._audible() or stage.time_scale > 1.8:
		return false
	if _bank == null:
		_bank = Voices.new()
		_muted = not _bank.open(Voices.language())
	return not _muted


## Pede uma fala. `side`: de quem é o lance; `hold`: segundos que ela aceita esperar a vez.
func say(what: String, side := -1, hold := 0.7, after := 0.0) -> void:
	if not _on() or not _bank.lines.has(what):
		return
	var prio := int(HEAD.get(what, 2))
	var item := {"key": what, "side": side, "prio": prio, "from": _now + after, "until": _now + after + hold}
	if after <= 0.0 and (not talking() or prio >= _prio + 2):
		_start(item)
		return
	_wait = _wait.filter(func(w: Dictionary) -> bool: return String(w.key) != what)
	_wait.append(item)


func _start(item: Dictionary) -> void:
	var line: Dictionary = _bank.lines[item.key]
	var take := _take(String(item.key), line.t)
	if take.is_empty():
		return
	var side := int(item.side)
	var text := String(take.s)
	_parts.clear()
	if not text.contains("@"):
		_parts.append(_bank.clip(take.c))
	elif side in [0, 1]:
		var named: bool = take.has("c") and _bank.has_name(_names[side])
		if take.has("r"):
			# O nome faz falta na frase: sem ele gravado, vai a versão com o canto.
			if named:
				_parts = [_bank.clip(take.c), _bank.name_clip(_names[side])]
				text = text.replace("@", _names[side] + "!")
			else:
				_parts.append(_bank.clip(take["r" if side == 0 else "b"]))
				text = text.replace("@", corner_name(side))
		else:
			_parts.append(_bank.clip(take.c))
			# Narrador de verdade não repete o nome a cada golpe.
			if named and (_last_name != side or _rng.randf() < 0.35):
				_parts.append(_bank.name_clip(_names[side]))
				_last_name = side
				text = text.replace("@", _names[side] + "!")
	else:
		if not take.has("c") or take.has("r"):
			return
		_parts.append(_bank.clip(take.c))
	text = text.replace(" @", "").strip_edges()
	caption = text.left(1).to_upper() + text.substr(1)
	speaker = int(line.v)
	key = String(item.key)
	_prio = int(item.prio)
	_player.volume_db = -1.0 if speaker == 0 else -2.0
	Sfx.voice_over(true)
	_next_part()


static func corner_name(side: int) -> String:
	return String({"pt": ["o canto vermelho", "o canto azul"], "es": ["la esquina roja", "la esquina azul"]}.get(Voices.language(), ["the red corner", "the blue corner"])[side])


## Uma variação que ainda não saiu nesta volta. Numa luta de mulheres, as frases no masculino ficam de fora.
## O motor viu o atleta apagar de vez neste nocaute.
var _out_cold := false


func _take(key: String, takes: Array) -> Dictionary:
	if key == "nocaute" and not _out_cold:
		# A última tomada de cada língua diz que ele apagou: só serve quando o motor viu isso.
		takes = takes.slice(0, -1)
	var bag: Array = _bags.get(key, [])
	if bag.is_empty():
		for i in takes.size():
			if not (_women and (takes[i] as Dictionary).has("m")):
				bag.append(i)
		if bag.size() > 1:
			bag.erase(int(_used.get(key, -1)))
	if bag.is_empty():
		return {}
	var pick := int(bag.pop_at(_rng.randi() % bag.size()))
	_bags[key] = bag
	_used[key] = pick
	return takes[pick]


func _next_part() -> void:
	var clip: AudioStreamMP3 = _parts.pop_front()
	if clip == null:
		_rest()
		return
	_left_s = clip.get_length()
	_player.stream = clip
	if not offline or loud:
		_player.play()


func _process(delta: float) -> void:
	if stage == null:
		return
	# O palco parado (pausa, mapa de danos, aplicativo em segundo plano) segura a voz no meio da palavra.
	var frozen := follow and not stage.is_processing()
	if _player.stream_paused != frozen:
		_player.stream_paused = frozen
	if frozen:
		return
	_now += delta
	if talking() and AppSettings.booth == 0:
		hush()
	_left_s -= delta
	if talking() and (_left_s <= 0.0 if offline else not _player.playing):
		if _parts.is_empty():
			_rest()
		else:
			_next_part()
	if not talking():
		_idle += delta
		_serve()
	_watch(delta)


func _serve() -> void:
	var best := -1
	for i in range(_wait.size() - 1, -1, -1):
		if _now > float(_wait[i].until):
			_wait.remove_at(i)
			best -= 1 if best > i else 0
		elif _now >= float(_wait[i].from) and (best < 0 or int(_wait[i].prio) > int(_wait[best].prio)):
			best = i
	if best >= 0:
		_start(_wait.pop_at(best))


# --- O que a imagem mostra ---------------------------------------------------------------------

## Entradas, reprises, silêncios e o resultado: nada disso é lance do motor.
func _watch(delta: float) -> void:
	if stage._walk_on() and stage._wk != null:
		if stage._wk.opening():
			# A casa por cima, antes do primeiro atleta: o narrador diz que luta é.
			_open_show()
		var who: int = stage._wk.who()
		if who != _walker and stage._wk.local_t() > 1.2:
			_walker = who
			_open_show()
			say("entra", who, 9.0)
			# Depois do nome, a história de quem está entrando.
			say(_tale(who, "entra_c"), -1, 12.0, 5.4)
			say(_tale(who, "entra_d"), -1, 7.0, 14.0)
	var replaying: bool = stage.in_replay()
	if replaying and not _was_replay:
		_wait.clear()
		_replays += 1
		say("reprise", -1, 2.0, 0.15)
		_say_replay()
	_was_replay = replaying
	if stage._ended and not _finished:
		# Luta que foi para os juízes: o motor não manda o lance do fim.
		_finished = true
		_live = false
		_wait.clear()
		say("decisao", -1, 3.0)
	if _finished:
		# A cabine se cala enquanto o locutor da arena lê as notas e dá o nome.
		if not _announced and stage._ann_said and not replaying and not stage.ring_voice.talking(stage._rt):
			var card_of: Dictionary = stage.result_info
			var text := stage._ann_caption
			official(int(card_of.get("side", stage._winner)), stage._ann_belt, text.contains("AINDA") or text.contains("CONTINUA"),
				String(card_of.get("method", "")).to_lower().contains(I18n.t("decisão dividida")))
		return
	if replaying:
		return
	if _opening:
		_opening_bell()
	var left := UfcTv._secs(String(stage.bug.get("clock", "")))
	if left != _left:
		_left = left
		_on_clock(left)
	if not _live:
		return
	if String(stage.st.get("pos", "")) == "chao" and int(stage.st.get("top", -1)) in [0, 1]:
		_ctrl[int(stage.st.top)] += delta * stage.time_scale
	if not talking() and _wait.is_empty() and _idle > QUIET:
		_fill()


func _open_show() -> void:
	if _opened:
		return
	_opened = true
	say("abre_titulo" if _bout.get("title", false) else ("abre_principal" if _bout.get("main", false) else "abre"), -1, 4.0)


## A próxima história do atleta que a mesa ainda não contou; sem ela, a fala geral.
func _tale(side: int, otherwise: String) -> String:
	if not _on():
		return otherwise
	var mine: Array = _tales[side]
	while not mine.is_empty():
		var key := String(mine.pop_front())
		# A mesma história não se conta dos dois, e só entra o que está gravado neste idioma.
		if not _once.has(key) and _bank.lines.has(key):
			_once[key] = true
			return key
	return otherwise


## O que a mesa conta dos dois antes do primeiro gongo. O resto fica para quando a luta esfriar.
func _preview() -> void:
	if not _facts.is_empty():
		_fact_at = _now
		say(_facts.pop_front(), -1, 6.0, 0.4)


func _say_replay() -> void:
	var beat := _last_hit
	var type := String(beat.get("type", "golpe"))
	var info: Dictionary = stage.replay_info() if stage.has_method("replay_info") else {}
	if info.get("beat", {}) is Dictionary and not (info.get("beat", {}) as Dictionary).is_empty():
		type = String(info.beat.get("type", type))
	if stage._ended and stage._method == "FIN" or type in ["fin", "gnp", "raspa", "passa"]:
		say("reprise_chao", -1, 5.0, 1.8)
	elif type in ["queda", "mat_return"]:
		say("reprise_queda", -1, 5.0, 1.8)
	else:
		say("reprise_golpe", -1, 5.0, 1.8)


## Com a luta fria, a cabine conversa: número do round quando há o que dizer, leitura quando não há.
func _fill() -> void:
	if stage._act.get("intro", false):
		return
	_idle = 0.0
	if _round <= 2 and not _facts.is_empty() and _now - _fact_at > 42.0 and _idle_fight() and String(stage.st.get("pos", "")) == "solto":
		_fact_at = _now
		say(_facts.pop_front(), -1, 1.0)
		return
	if _now - _analyst_at > 7.0:
		var pick := _analysis()
		if pick.size() == 2:
			_analyst_at = _now
			_said[pick[0]] = true
			say(pick[0], pick[1], 1.0)
			return
	# Uma voz puxa a outra: narrador, comentarista, narrador.
	var pos := String(stage.st.get("pos", ""))
	var guest := speaker == 0
	var topic := "papo"
	if pos == "chao":
		topic = "chao_c" if guest else "chao"
	elif pos == "clinch":
		topic = "clinch_c" if guest else ""
	elif not guest:
		topic = "estudo" if _idle_fight() else ""
	elif _now - float(_told.get("estudo_c", -99.0)) > 40.0 and _idle_fight():
		topic = "estudo_c"
	# O mesmo assunto não volta em menos de meio minuto.
	if topic != "" and _now - float(_told.get(topic, -99.0)) > float(REST.get(topic, 24.0)):
		_told[topic] = _now
		say(topic, -1, 1.0)
	else:
		# Sem assunto, passa a vez para o outro na próxima brecha.
		speaker = 1 - speaker


func _idle_fight() -> bool:
	return _now - float(_last_blow.at) > 2.5


## A primeira observação que ainda não saiu no round. Tudo vem dos números que a tela mostra.
func _analysis() -> Array:
	var a: Dictionary = stage._stat[0]
	var b: Dictionary = stage._stat[1]
	var pair := [a, b]
	var gap := int(a.get("g", 0)) - int(b.get("g", 0))
	var out := []
	for i in 2:
		var me: Dictionary = pair[i]
		var rival: Dictionary = pair[1 - i]
		if float(stage.stamina[i]) < 0.34:
			out.append(["s_cansado", i])
		if (stage.rigs[i] as Rig2D).guard_load > 0.58:
			out.append(["s_guarda", i])
		if int(me.get("p", 0)) >= 5:
			out.append(["s_perna", -1])
		if int(me.get("c", 0)) >= 6:
			out.append(["s_corpo", -1])
		if _ctrl[i] >= 45.0:
			out.append(["s_controle", i])
		if int(rival.get("qa", 0)) >= 3 and int(rival.get("q", 0)) == 0:
			out.append(["s_defesa", -1])
		if int(me.get("a", 0)) >= 14 and int(me.get("g", 0)) >= 0.66 * int(me.get("a", 0)):
			out.append(["s_precisao", -1])
	if absi(gap) >= 6:
		var ahead := 0 if gap > 0 else 1
		out.append(["s_virada" if _said.get("trail", -1) == ahead else "s_frente", ahead])
		if not _said.has("trail"):
			_said["trail"] = 1 - ahead
	elif int(a.get("g", 0)) + int(b.get("g", 0)) >= 14 and absi(gap) <= 2:
		out.append(["s_igual", -1])
	for item: Array in _rare():
		if not _once.has(item[0]):
			_once[item[0]] = true
			return item
	for item: Array in out:
		if not _said.has(item[0]):
			return item
	return []


## O que muda a luta e se diz uma vez só: corte, queda na lona, campeão em perigo, quem já não vence nos pontos.
func _rare() -> Array:
	var out := []
	var sum := total()
	var behind := 0 if sum[1] - sum[0] >= 2 else (1 if sum[0] - sum[1] >= 2 else -1)
	if behind >= 0 and _round == stage.round_total():
		out.append(["s_precisa", behind])
	elif behind >= 0 and _bout.get("title", false) and bool((stage._info[behind] as Dictionary).get("champ", false)):
		out.append(["s_campeao", -1])
	for i in 2:
		if int((stage._stat[i] as Dictionary).get("kd", 0)) >= 1 and _now - float(flash.get("at", -99.0)) > 20.0:
			out.append(["s_kd", -1])
		if stage.rigs[i].cut > 0.42:
			out.append(["s_corte", -1])
	if float(stage.stamina[0]) < 0.38 and float(stage.stamina[1]) < 0.38:
		out.append(["s_cansados", -1])
	return out


## O que a mesa sabe da luta antes do gongo.
static func brief(w: GameWorld, bout: Bout) -> Dictionary:
	var a := w.fighter(bout.a)
	var b := w.fighter(bout.b)
	var ev := w.event(bout.event_id)
	var kinds: Array = []
	for f: Fighter in [a, b]:
		kinds.append("chao" if Styles.family(f.base) == "agarrada" else "trocacao")
	# Numa luta já feita a ficha é a de depois: sequência e invencibilidade não valem mais como "antes".
	var fresh := bout.status != "feita"
	var unbeaten := false
	for f: Fighter in [a, b]:
		unbeaten = unbeaten or (fresh and int(f.record.get("l", 0)) == 0 and int(f.record.get("w", 0)) >= 5)
	var edge := OfferRead.chance(a, b, w)
	var belt := bout.title or bout.interim or not bout.belt.is_empty()
	var away := ev != null and a.nation != b.nation
	var ranks := [Rankings.rank_at(w, a, bout.division), Rankings.rank_at(w, b, bout.division)]
	var ages := [w.age_of(a), w.age_of(b)]
	var missed: Array = bout.weigh.get("missed", [])
	var tales: Array = []
	for i in 2:
		var f: Fighter = [a, b][i]
		tales.append(Story.of(f, {"week": w.week, "age": ages[i], "rank": ranks[i], "title": belt, "home": away and ev.nation == f.nation,
			"missed": f.id in missed, "late": bout.short_notice == f.id, "fresh": fresh}))
	return {"title": belt, "main": bout.main_event, "styles": kinds, "favorite": "0" if edge >= 0.72 else ("1" if edge <= 0.28 else ""), "tales": tales,
		"pair": Story.pair(a, b, {"farpas": String(bout.press.get("k", "")) == "provocar", "rival": Rivalry.heat(w, a, b) >= Rivalry.NAMED,
			"rematch": not Rivalry.h2h_text(a, b.id).is_empty(), "title": belt, "ranks": ranks, "unbeaten": unbeaten, "ages": ages,
			"home": away and ev.nation in [a.nation, b.nation], "reach": absi(a.reach_cm - b.reach_cm) >= 11, "styles": kinds})}


## O mesmo no boxe, onde a mesa só tem a ficha de cada um.
static func ring_brief(w: GameWorld, a: Fighter, b: Fighter, belt: bool, fresh: bool) -> Dictionary:
	var tales: Array = []
	var ages := [w.age_of(a), w.age_of(b)]
	for i in 2:
		tales.append(Story.of([a, b][i], {"week": w.week, "age": ages[i], "fresh": fresh}))
	var d := {"title": belt, "styles": ["trocacao", "trocacao"], "ages": ages, "reach": absi(a.reach_cm - b.reach_cm) >= 11}
	d.merge({"pair": Story.pair(a, b, d), "tales": tales})
	return d


# --- Os lances ----------------------------------------------------------------------------------

static func blow(k: String) -> String:
	if k.contains("girator") or k.contains("rodad") or k.contains("backfist") or k in ["chute_gancho", "chute_machado"]:
		return "giratorio"
	if k.begins_with("jab"):
		return "jab"
	if k.begins_with("overhand") or k.begins_with("superman"):
		return "overhand"
	if k.begins_with("upper"):
		return "uppercut"
	if k.begins_with("gancho") or k.begins_with("cruzado"):
		return "cruzado"
	if k.begins_with("cotovel"):
		return "cotovelo"
	if k.begins_with("joelh"):
		return "joelho"
	if k.begins_with("chute_front") or k.begins_with("chute_lateral") or k.begins_with("teep"):
		return "frontal"
	if k.begins_with("chute_alto") or k.begins_with("chute_pergunta"):
		return "chute_alto"
	if k.begins_with("chute"):
		return "chute"
	return "direto"


func _on_impact(beat: Dictionary, blocked: bool) -> void:
	if not blocked:
		_last_hit = beat
	var side := int(beat.get("side", -1))
	if side < 0 or _finished:
		return
	if blocked:
		if float(beat.get("chk", 0.0)) > 0.0:
			say("travou", -1, 0.3)
		elif String(beat.get("def", "")) == "parry" and not talking() and _idle > 1.2 and _now - float(_told.get("aparou", -99.0)) > 14.0:
			_told["aparou"] = _now
			say("aparou", 1 - side, 0.3)
		elif not talking() and _idle > 1.6 and _rng.randf() < 0.35:
			say("bloqueou", -1, 0.2)
		return
	var k := String(beat.get("k", beat.get("gk", "")))
	var zone := String(beat.get("z", "head"))
	var hard := clampf(float(beat.get("dmg", 0.5)), 0.0, 2.5)
	var ground := String(beat.get("type", "")) == "gnp"
	var chained: bool = side == int(_last_blow.side) and _now - float(_last_blow.at) < 1.5
	var traded: bool = side != int(_last_blow.side) and _now - float(_last_blow.at) < 0.9 and hard > 0.6
	_last_blow = {"side": side, "at": _now, "n": int(_last_blow.n) + 1 if chained else 1}
	if ground:
		if hard > 1.0:
			say("gnp_forte", side, 0.5)
		elif _idle > 1.0 and _now - float(_told.get("gnp", -99.0)) > 9.0:
			_told["gnp"] = _now
			say("gnp", side, 0.3)
		return
	var key := blow(k)
	if key == "chute":
		key = "chute_perna" if zone in ["leg", "legs"] else ("chute_corpo" if zone == "body" else "chute_alto")
	elif key in ["jab", "direto", "cruzado", "uppercut"] and zone == "body":
		key = "corpo"
	if bool(beat.get("ctr", false)) and hard > 0.45 and _now - float(_told.get("contra", -99.0)) > 9.0 and _rng.randf() < 0.7:
		_told["contra"] = _now
		say("contra", side, 0.5)
	elif hard > 1.05 and _rng.randf() < 0.45:
		say("contra" if beat.get("ctr", false) else "forte", side, 0.5)
	elif int(_last_blow.n) >= 3:
		_last_blow.n = 0
		say("serie", side, 0.5)
	elif traded and not _said.has("troca"):
		_said["troca"] = true
		say("troca", -1, 0.4)
	elif key in ["chute_alto", "giratorio"] or hard > 0.8:
		say(key, side, 0.45)
	elif not talking() and _idle > (1.1 if key == "jab" else 0.45) and _rng.randf() < (0.4 if key == "jab" else 0.8):
		say(key, side, 0.25)


const SUBS := {"mata_leao": "f_mata_leao", "guilhotina": "f_guilhotina", "triangulo": "f_triangulo", "chave_braco": "f_braco", "kimura": "f_ombro",
	"americana": "f_ombro", "omoplata": "f_ombro", "chave_calcanhar": "f_perna", "chave_joelho": "f_perna", "botinha": "f_perna"}
const HOLDS := {"norte_sul": "h_norte_sul", "joelho": "h_joelho", "borboleta": "h_borboleta", "em_pe": "h_em_pe", "alta": "h_alta",
	"tartaruga": "h_tartaruga", "brucos": "h_brucos"}


func _on_event(b: Dictionary) -> void:
	var side := int(b.get("side", -1))
	if _down >= 0 and String(b.type) in ["levanta", "golpe", "clinch", "estudo"] and not _finished:
		if String(b.type) == "levanta" or side == _down:
			say("sobreviveu", -1, 1.5)
		_down = -1
	match String(b.type):
		"round":
			_bell(int(b.get("n", 1)))
		"fim_round":
			_close_round(int(b.get("n", 1)), b.get("rs", []))
		"kd":
			flash = {"key": "kd", "side": side, "at": _now, "n": int(stage._stat[clampi(side, 0, 1)].get("kd", 1))}
			_down = 1 - side
			say("kd", side, 1.0)
			say("kd_c", -1, 3.0, 1.6)
		"balanca":
			say("abalou", -1, 0.8)
			if _rng.randf() < 0.6:
				say("abalou_c", -1, 2.5, 1.3)
		"queda", "mat_return":
			if b.get("ok", true):
				flash = {"key": "queda", "side": side, "at": _now, "n": int(stage._stat[clampi(side, 0, 1)].get("q", 1))}
				say("volta_chao" if String(b.type) == "mat_return" else "queda", side, 0.8, 0.25)
				if _rng.randf() < 0.4:
					say("queda_c", -1, 2.5, 1.6)
			else:
				say("queda_def", 1 - side, 0.8, 0.2)
		"puxa_guarda":
			say("puxa", side)
		"clinch":
			if _idle > 1.0:
				say("grade" if bool(stage.st.get("cage", false)) else "clinch", side, 0.5)
		"solta":
			if b.get("referee", false):
				say("arbitro")
			elif _idle > 2.0:
				say("solta")
		"passa":
			var spot := String(b.get("g", ""))
			say("montada" if spot == "montada" else ("costas" if spot == "costas" else "passa"), side, 0.8)
		"raspa":
			say("raspa", side, 0.8)
		"repoe":
			say("repoe", side, 0.4)
		"disputa":
			var to := String(b.get("to", ""))
			if String(b.get("attempt", "")) == "troca" and HOLDS.has(to):
				say(HOLDS[to], int(b.get("by", side)) if int(b.get("by", side)) in [0, 1] else side, 0.5)
		"levanta":
			if b.get("referee", false):
				say("arbitro")
			else:
				say("levanta", side, 0.6)
		"aviso":
			say("aviso")
		"medico":
			if not b.get("stop", false):
				say("medico", -1, 1.5)
		"fin":
			if b.get("lock", false):
				say("encaixou", -1, 1.0)
			else:
				say(String(SUBS.get(String(b.get("sub", "")), "f_estrangula")), side, 0.8)
		"aperta":
			say("aperta" if int(b.get("n", 1)) % 2 == 1 else "aperta_c", -1, 0.5)
		"escapa":
			say("escapou", side, 1.0)
		"fim":
			_end(b)
		"luvas":
			if b.get("ok", true):
				say("luvas", -1, 1.0)
			else:
				say("luvas_nao", side, 1.0)
		"socorro":
			say("socorro_bem" if b.get("up", false) else "socorro", -1, 4.0, 0.3)
		"comemora":
			say("comemora", side, 3.0)


func _bell(n: int) -> void:
	_round = n
	_live = n > 1
	_opening = n == 1
	_said.clear()
	_ctrl = [0.0, 0.0]
	_last_blow = {"side": -1, "at": _now, "n": 0}
	_down = -1
	_analyst_at = _now + 6.0
	if n > 1:
		_call_round(n)


## O lance do primeiro round abre a apresentação: o gongo só toca quando ela acaba.
func _opening_bell() -> void:
	if stage._intro_p() >= 0.0:
		if not _measured and stage._tape_k() > 0.3 and not stage._walk_on():
			_measured = true
			say("ficha", -1, 1.5)
			_preview()
		if _walker < 0 and not stage._walk_on():
			_walker = 2
			_open_show()
	elif not stage.holding():
		_opening = false
		_live = true
		_analyst_at = _now + 6.0
		_call_round(1)


func _on_clock(left: int) -> void:
	if not _live or left <= 0:
		return
	if left <= 60 and left > 50 and not _said.has("minuto"):
		_said["minuto"] = true
		say("minuto_final" if _round == stage.round_total() and _round > 1 else "minuto", -1, 4.0)
	elif left <= 10 and not _said.has("dez"):
		_said["dez"] = true
		say("dez", -1, 1.5)


func _call_round(n: int) -> void:
	var last: bool = n == stage.round_total() and n > 1
	say("r_ultimo" if last else ("r%d" % n if n <= 5 else "rx"), -1, 2.0, 0.9)


## A papeleta da cabine: quem bateu mais, derrubou mais e controlou mais. Não é a dos juízes, que segue secreta.
func _close_round(n: int, rows: Array) -> void:
	_live = false
	_wait.clear()
	var worth := [0.0, 0.0]
	for i in 2:
		var row: Dictionary = rows[i] if rows.size() == 2 else {}
		var seen: Dictionary = stage._stat[i]
		worth[i] = float(row.get("sig_land", seen.get("g", 0))) + 11.0 * float(row.get("kd", seen.get("kd", 0))) \
			+ 3.0 * float(row.get("td", seen.get("q", 0))) + float(row.get("ctrl", _ctrl[i])) / 18.0 + 3.0 * float(row.get("sub_att", seen.get("sub", 0)))
	var who := 0 if worth[0] >= worth[1] else 1
	var lead: float = absf(worth[0] - worth[1])
	var wide: bool = lead > 26.0 and worth[1 - who] < 0.4 * worth[who]
	if card.size() < n:
		var points := [8 if wide else 9, 8 if wide else 9]
		points[who] = 10
		card.append(points)
	say("fim_round", -1, 1.5)
	if worth[0] + worth[1] < 1.0 or n >= stage.round_total():
		return
	say("round_dominio" if wide else ("round_claro" if lead > 7.0 else "round_apertado"), who, 7.0, 1.4)
	var sum := total()
	if absi(sum[0] - sum[1]) >= 2:
		say("canto_frente" if _rng.randf() < 0.5 else "canto_atras", -1, 9.0, 6.5)


func total() -> Array:
	var sum := [0, 0]
	for row: Array in card:
		sum[0] += int(row[0])
		sum[1] += int(row[1])
	return sum


func _end(b: Dictionary) -> void:
	_finished = true
	_live = false
	_wait.clear()
	var side := int(b.get("side", -1))
	var how := String(b.get("m", ""))
	if b.get("medical", false):
		say("tko_medico", side, 2.0)
	elif how == "FIN":
		say("dormiu" if String(b.get("how", "")) == "sleep" else "finaliza", side, 2.0)
	elif how in ["KO", "TKO"]:
		_out_cold = String(b.get("ko", "")) == "apaga"
		say("nocaute" if how == "KO" else "tko", side, 2.0)
	else:
		say("decisao", -1, 3.0)
		return
	var sum := total()
	var clock := UfcTv._secs(String(stage.bug.get("clock", "")))
	if side in [0, 1] and sum[1 - side] - sum[side] >= 2:
		say("fim_virada", -1, 6.0, 2.2)
	elif _round == 1 and int(stage.bug.get("duration", 300)) - clock < 60:
		say("fim_rapido", -1, 6.0, 2.2)
	elif side in [0, 1] and String(_bout.get("favorite", "")) == str(1 - side):
		say("fim_zebra", -1, 6.0, 2.2)
	else:
		say("fim_c", -1, 6.0, 2.2)


## O resultado oficial, depois do locutor da arena. `belt`: vale cinturão; `kept`: o campeão continua.
func official(side: int, belt: bool, kept: bool, split: bool) -> void:
	if _announced:
		return
	_announced = true
	if not _finished:
		_finished = true
		_live = false
	_wait.clear()
	if side < 0:
		say("empate", -1, 3.0)
		return
	say(("defende" if kept else "campeao") if belt else "vence", side, 6.0, 0.6)
	var after := Story.outro(_bout.get("tales", [[], []])[side], _bout.get("tales", [[], []])[1 - side], belt)
	if split:
		say("dividida", -1, 8.0, 3.0)
	elif after != "":
		say(after, -1, 8.0, 3.4)
	say("tchau", -1, 9.0, 7.0)
