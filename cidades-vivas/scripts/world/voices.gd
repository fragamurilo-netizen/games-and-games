class_name Voices
extends Node3D
## A voz dos moradores: o que a pessoa diz (Person.say) sai da boca dela, em áudio, com o timbre
## dela. As vozes ficam gravadas em assets/vozes/<banco>.voz (tools/content/vozes.py) e cada
## pessoa tem sempre o mesmo banco e o mesmo tom, pela idade, pelo sexo e pelo número dela.
## Fala sem gravação (nova, ou com nome de lugar no meio) sai em simlish, na mesma voz.
## Quem está numa conversa longa puxa assunto baixinho entre uma fala e outra.
## Nada aparece por cima da cabeça; a legenda no pé da tela é opcional (Opções).

const DIR := "res://assets/vozes/%s.voz"
const ENV_HZ := 25.0
const BUS := &"Vozes"
const CHAT_REACH := 3.2            ## até onde vai o par de uma conversa
const PHONE := ["telefone"]


## Uma pessoa falando agora.
class Speech:
	var person: Person
	var body: NpcBody
	var node: AudioStreamPlayer3D
	var text := ""
	var env := PackedByteArray()
	var t := 0.0
	var secs := 0.0
	var gain := 0.0
	var murmur := false


## Conversa de fundo entre duas pessoas: assunto, de quem é a vez e quando.
class Chat:
	var lines: Array = []
	var turn := 0
	var next := 0.0
	var seen := 0.0


static var cfg: Dictionary = {}
static var _index: Dictionary = {}    # banco -> {texto: [posição absoluta, tamanho, ms]}

var game: Node
var active: Dictionary = {}           # id da pessoa -> Speech
var stats := {"falas": 0, "simlish": 0, "burburinho": 0}
var _heard: Dictionary = {}           # id -> último Person.said já tratado
var _chats: Dictionary = {}           # "a:b" -> Chat
var _files: Dictionary = {}           # banco -> FileAccess
var _free: Array[AudioStreamPlayer3D] = []
var _ear: AudioListener3D
var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _chat_t := 0.0
var _topics: Dictionary = {}
var _phone: Array = []


func setup(g: Node) -> void:
	game = g
	name = "Vozes"
	_rng.seed = int(DB.cfg("semente", 2026)) + 808
	_load()
	ensure_bus()
	var life: Dictionary = game.life.cfg if game.get("life") else {}
	_phone = (life.get("falas", {}) as Dictionary).get("papo_resposta", [])
	var subjects: Dictionary = (life.get("rodas", {}) as Dictionary).get("assuntos", {})
	for kind: String in subjects:
		var open: Array = []
		for item: Dictionary in subjects[kind]:
			if not (item.has("horario") or item.has("tempo") or item.has("humor")):
				open.append(item.falas)
		_topics[kind] = open
	_ear = AudioListener3D.new()
	add_child(_ear)
	_ear.make_current()


static func ensure_bus() -> int:
	var i := AudioServer.get_bus_index(BUS)
	if i < 0:
		AudioServer.add_bus()
		i = AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, &"Master")
	return i


static func _load() -> void:
	if not cfg.is_empty():
		return
	cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/life/vozes.json"))
	for b: Dictionary in cfg.bancos:
		var f := FileAccess.open(DIR % b.id, FileAccess.READ)
		if f == null or f.get_buffer(4).get_string_from_ascii() != "CVV1":
			push_error("voz sem gravação: %s" % b.id)
			continue
		var size := f.get_32()
		var head: Dictionary = JSON.parse_string(f.get_buffer(size).get_string_from_utf8())
		var lines: Dictionary = head.falas
		for text: String in lines:
			lines[text][0] = int(lines[text][0]) + 8 + size
		_index[b.id] = lines


# ------------------------------------------------------------------ de quem é cada voz

## Banco e tom da pessoa. O banco vem da faixa de idade e do sexo; o tom varia um pouco de uma
## para outra, e sobe no adolescente e desce no idoso.
static func voice_of(p: Person) -> Dictionary:
	_load()
	var who := "crianca" if p.age < 13 else p.sex
	var age := maxi(p.age, 5)
	var options: Array = []
	for b: Dictionary in cfg.bancos:
		if b.quem == who and age >= int(b.idade[0]) and age <= int(b.idade[1]) and _index.has(b.id):
			options.append(b.id)
	if options.is_empty():
		return {}
	var h := hash("%d voz" % p.id)
	var vary := float(cfg.tom_varia)
	var tone := 1.0 + lerpf(-vary, vary, float((h >> 8) % 1000) / 999.0)
	if p.age < 5:
		tone *= 1.08
	elif p.age >= 13 and p.age < 18:
		tone *= float(cfg.tom_adolescente)
	elif p.age >= 68:
		tone *= float(cfg.tom_idoso)
	return {"banco": options[h % options.size()], "tom": tone}


## A gravação que serve para o texto: a própria fala ou, sem ela, um simlish do mesmo jeito
## (pergunta, grito, resposta curta). O mesmo texto na mesma pessoa dá sempre o mesmo som.
static func clip_for(bank: String, text: String) -> String:
	if (_index[bank] as Dictionary).has(text):
		return text
	var kind := "frase"
	if text.ends_with("?"):
		kind = "pergunta"
	elif text.ends_with("!"):
		kind = "grito"
	elif text.length() < 12:
		kind = "curta"
	var pool: Array = cfg.simlish[kind]
	return pool[hash(text) % pool.size()]


## Quantos segundos a pessoa leva para dizer o texto (0 = sem voz).
static func length(p: Person, text: String) -> float:
	if text == "":
		return 0.0
	var v := voice_of(p)
	if v.is_empty():
		return 0.0
	var clip: Array = _index[v.banco].get(clip_for(v.banco, text), [])
	return 0.0 if clip.is_empty() else float(clip[2]) * 0.001 / float(v.tom)


static func has_recording(p: Person, text: String) -> bool:
	var v := voice_of(p)
	return not v.is_empty() and (_index[v.banco] as Dictionary).has(text)


# ------------------------------------------------------------------ laço

func _process(delta: float) -> void:
	_clock += delta
	_place_ear()
	for id: int in active.keys():
		_follow(active[id], delta)
	if game.npcs == null:
		return
	var bodies: Dictionary = game.npcs.bodies
	for id: int in bodies:
		var nb: NpcBody = bodies[id]
		var p := nb.person
		if int(_heard.get(id, 0)) == p.said:
			continue
		_heard[id] = p.said
		if p.line == "":
			_stop(id)
		elif nb.visible:
			start(nb, p.line)
	_chat_t -= delta
	if _chat_t <= 0.0:
		_chat_t = 0.25
		_murmurs(bodies)
		for id: int in _heard.keys():
			if not bodies.has(id):
				_heard.erase(id)


## O ouvido fica perto do jogador, e não na câmera isométrica, que está a 90 m de altura. Com o
## zoom aberto ele recua e tudo soa mais longe. Em primeira ou terceira pessoa é a própria câmera.
func _place_ear() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position
	var rig := cam.get_parent() as CameraRig
	if rig and cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		at = rig.focus + Vector3.UP * 1.6 + cam.global_basis.z * clampf(cam.size * 0.2, 1.5, 16.0)
	_ear.global_transform = Transform3D(cam.global_basis.orthonormalized(), at)


func _follow(s: Speech, delta: float) -> void:
	s.t += delta
	if s.t >= s.secs or not is_instance_valid(s.body) or not s.body.visible or not s.person.alive():
		_stop(s.person.id)
		return
	# a fala some da pessoa quando ela é interrompida (fugiu, morreu, saiu dali)
	if not s.murmur and s.person.line != s.text:
		_stop(s.person.id)
		return
	s.node.global_position = s.body.global_position + Vector3.UP * s.body.head_h
	s.node.volume_db = s.gain + _wall(s.person)


## Quem está dentro de um prédio soa abafado para quem está fora dele, e o contrário.
func _wall(p: Person) -> float:
	return 0.0 if p.bid == game.npcs._observer_bid else float(cfg.parede_db)


## Quanto a boca está aberta agora (0 a 1); -1 = quem fala não tem som tocando.
func mouth(p: Person) -> float:
	var s: Speech = active.get(p.id)
	if s == null or s.env.is_empty():
		return -1.0 if p.line != "" else 0.0
	var at := s.t / s.secs * s.env.size()
	var i := mini(int(at), s.env.size() - 1)
	return lerpf(s.env[i], s.env[mini(i + 1, s.env.size() - 1)], at - int(at)) / 255.0


# ------------------------------------------------------------------ falar

func start(nb: NpcBody, text: String, murmur := false) -> bool:
	var p := nb.person
	if Clock.boost > 1.0:
		return false
	var v := voice_of(p)
	if v.is_empty():
		return false
	var shout := text.ends_with("!") and not murmur
	var reach := float(cfg.alcance_grito if shout else cfg.alcance)
	var far := _ear.global_position.distance_to(nb.global_position)
	if far > reach or not _make_room(far, murmur):
		return false
	var clip := clip_for(v.banco, text)
	var spot: Array = _index[v.banco].get(clip, [])
	if spot.is_empty():
		return false
	if not murmur:
		_hush(nb)
	_stop(p.id)
	if not _files.has(v.banco):
		_files[v.banco] = FileAccess.open(DIR % v.banco, FileAccess.READ)
	var f: FileAccess = _files[v.banco]
	f.seek(int(spot[0]))
	var n := f.get_16()
	var s := Speech.new()
	s.env = f.get_buffer(n)
	s.person = p
	s.body = nb
	s.text = text
	s.murmur = murmur
	s.secs = float(spot[2]) * 0.001 / float(v.tom)
	s.gain = float(cfg.volume_db) + (float(cfg.grito_db) if shout else 0.0) + (float(cfg.burburinho_db) if murmur else 0.0)
	s.node = _player()
	s.node.stream = AudioStreamOggVorbis.load_from_buffer(f.get_buffer(int(spot[1]) - 2 - n))
	s.node.pitch_scale = float(v.tom)
	s.node.max_distance = reach * 1.25
	s.node.global_position = nb.global_position + Vector3.UP * nb.head_h
	s.node.volume_db = s.gain + _wall(p)
	s.node.play()
	active[p.id] = s
	stats["burburinho" if murmur else "falas"] += 1
	if clip != text:
		stats["simlish"] += 1
	return true


## No máximo cfg.juntas vozes ao mesmo tempo: fala de verdade tira o burburinho e quem está mais longe.
func _make_room(far: float, murmur: bool) -> bool:
	var murmurs := 0
	var worst := -1
	var worst_d := far
	for id: int in active:
		var s: Speech = active[id]
		murmurs += int(s.murmur)
		var d := _ear.global_position.distance_to(s.node.global_position) + (1000.0 if s.murmur else 0.0)
		if d > worst_d:
			worst_d = d
			worst = id
	if murmur:
		return murmurs < int(cfg.burburinho_juntas) and active.size() < int(cfg.juntas)
	if active.size() < int(cfg.juntas):
		return true
	if worst < 0:
		return false
	_stop(worst)
	return true


## Quem estava de conversa ao lado se cala para ouvir a fala.
func _hush(nb: NpcBody) -> void:
	for id: int in active.keys():
		var s: Speech = active[id]
		if s.murmur and s.person != nb.person and s.node.global_position.distance_to(nb.global_position) < CHAT_REACH:
			_stop(id)


func _stop(id: int) -> void:
	var s: Speech = active.get(id)
	if s == null:
		return
	active.erase(id)
	s.node.stop()
	s.node.stream = null
	_free.append(s.node)


func _player() -> AudioStreamPlayer3D:
	if not _free.is_empty():
		return _free.pop_back()
	var node := AudioStreamPlayer3D.new()
	node.bus = BUS
	node.unit_size = 5.0
	node.max_db = 6.0
	node.attenuation_filter_cutoff_hz = 9000.0
	add_child(node)
	return node


# ------------------------------------------------------------------ conversa de fundo

func _murmurs(bodies: Dictionary) -> void:
	var talking: Array[NpcBody] = []
	for nb: NpcBody in bodies.values():
		var p := nb.person
		if not nb.visible or p.state != Person.ACT or p.goal.has("roda_ativa"):
			continue
		if p.pose in PHONE:
			_on_phone(nb)
		elif String(p.goal.get("act", "")) == "conversar":
			talking.append(nb)
	var used: Dictionary = {}
	for a in talking:
		if used.has(a):
			continue
		var b := _partner(a, talking, used)
		if b == null:
			continue
		used[a] = true
		used[b] = true
		_converse(a, b)
	for key: String in _chats.keys():
		if _clock - (_chats[key] as Chat).seen > 5.0:
			_chats.erase(key)


func _partner(a: NpcBody, talking: Array[NpcBody], used: Dictionary) -> NpcBody:
	var best: NpcBody = null
	var near := CHAT_REACH
	for b in talking:
		if b == a or used.has(b):
			continue
		var d := a.global_position.distance_to(b.global_position)
		if d < near:
			near = d
			best = b
	return best


func _chat(key: String, first_wait: float) -> Chat:
	var c: Chat = _chats.get(key)
	if c == null:
		c = Chat.new()
		c.next = _clock + first_wait
		_chats[key] = c
	c.seen = _clock
	return c


func _wait() -> float:
	return _rng.randf_range(float(cfg.burburinho_pausa[0]), float(cfg.burburinho_pausa[1]))


func _converse(a: NpcBody, b: NpcBody) -> void:
	var pair := [a, b] if a.person.id < b.person.id else [b, a]
	var c := _chat("%d:%d" % [pair[0].person.id, pair[1].person.id], 1.5)
	if a.person.line != "" or b.person.line != "" or active.has(a.person.id) or active.has(b.person.id):
		c.next = _clock + _wait()
		return
	if _clock < c.next:
		return
	if c.turn >= c.lines.size():
		var youngest := mini(a.person.age, b.person.age)
		var pool: Array = _topics.get("brincar" if maxi(a.person.age, b.person.age) < 13 else ("praca" if youngest < 13 else "roda"), [])
		if pool.is_empty():
			return
		c.lines = pool[_rng.randi() % pool.size()]
		c.turn = 0
	if start(pair[c.turn % 2], c.lines[c.turn], true):
		c.turn += 1
	else:
		c.next = _clock + 2.0


func _on_phone(nb: NpcBody) -> void:
	var p := nb.person
	var c := _chat("tel:%d" % p.id, 1.0)
	if p.line != "" or active.has(p.id):
		c.next = _clock + _wait() * 2.5      # a outra ponta da linha está falando
	elif _clock >= c.next and not _phone.is_empty():
		start(nb, _phone[_rng.randi() % _phone.size()], true)
		c.next = _clock + 2.0


# ------------------------------------------------------------------ legenda

## O que se ouve com clareza agora, do mais perto para o mais longe: [quem, texto].
func captions(limit := 2) -> Array:
	var near: Array = []
	for s: Speech in active.values():
		if not s.murmur:
			near.append([_ear.global_position.distance_to(s.node.global_position), s])
	near.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var out: Array = []
	for e: Array in near.slice(0, limit):
		var p: Person = e[1].person
		var who := p.display_name()
		if not p.rel.has(-1):
			who = "Criança" if p.is_child() else ("Mulher" if p.sex == "f" else "Homem")
		out.append([who, e[1].text])
	return out
