extends RefCounted
## Uma sala de amigos. O anfitrião fixa as condições da rodada e cada
## computador executa sua própria tentativa. Nenhum objeto ou caminho
## de recurso é reconstruído de um pacote. Só recebemos campos escalares.
const Match := preload("res://scripts/core/local_match.gd")
const PORT := 28728
const PROTOCOL := "P23"
const MAX_PACKET := 192
enum State { OFF, WAIT, CONNECT, VERIFY, LOBBY, BUILD, HOLD, PLAY, FINISH, LOST }

var link: ENetMultiplayerPeer
var state := State.OFF
var host := false
var friend := 0
var pin := ""
var problem := ""
var event := {}
var country := "BRA"
var draw_seed := 0
var duration := 1
var level := 1
var match_data := Match.new()
var round_id := 0
var ready := false
var rival_ready := false
var rival_loaded := false
var remote_info := ""
var launch := false
var _age := 0.0
var _clock := 0.0


func close(keep_result := false) -> void:
	if link != null:
		link.close()
	link = null
	state = State.OFF
	friend = 0
	pin = ""
	problem = ""
	launch = false
	remote_info = ""
	_age = 0.0
	_clock = 0.0
	round_id = 0
	if not keep_result:
		match_data.reset()
	_reset_round()


func _reset_round() -> void:
	_clock = 0.0
	ready = false
	rival_ready = false
	rival_loaded = false
	remote_info = ""


func _lose(message: String) -> void:
	close(match_data.complete())
	problem = message
	state = State.LOST


func _init_link() -> void:
	close()
	link = ENetMultiplayerPeer.new()
	link.peer_connected.connect(_connected)
	link.peer_disconnected.connect(_disconnected)


func create(ev: Dictionary, cod: String, dur: int, dif: int, port := PORT, local_only := false) -> bool:
	_init_link()
	host = true
	event = ev
	country = cod
	duration = clampi(dur, 0, 3)
	level = clampi(dif, 0, 2)
	pin = "%06d" % (Crypto.new().generate_random_bytes(4).decode_u32(0) % 1000000)
	if local_only:
		link.set_bind_ip("127.0.0.1")
	if link.create_server(port, 1, 2) != OK:
		_lose("A porta UDP %d está ocupada ou indisponível." % port)
		return false
	state = State.WAIT
	return true


func join(address: String, code: String, port := PORT) -> bool:
	_init_link()
	host = false
	if not address.is_valid_ip_address() or code.length() != 6 or not code.is_valid_int():
		_lose("Confira o endereço e os seis dígitos do convite.")
		return false
	pin = code
	state = State.CONNECT
	if link.create_client(address, port, 2) != OK:
		_lose("Não foi possível iniciar a conexão.")
		return false
	return true


func _connected(id: int) -> void:
	if friend != 0 or state not in [State.WAIT, State.CONNECT]:
		return
	friend = id
	state = State.VERIFY
	_age = 0.0
	if not host:
		_send("JOIN|%s|%s" % [PROTOCOL, pin])


func _disconnected(id: int) -> void:
	if id == friend:
		# Não feche o ENet dentro da chamada de poll.
		friend = 0


func _send(line: String, live := false) -> void:
	if link == null or friend <= 0:
		return
	link.set_target_peer(friend)
	link.transfer_channel = 1 if live else 0
	link.transfer_mode = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED if live else MultiplayerPeer.TRANSFER_MODE_RELIABLE
	link.put_packet(line.to_ascii_buffer())


func tick(dt: float) -> void:
	if link == null:
		return
	_age += dt
	link.poll()
	if link.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED or (friend == 0 and state not in [State.WAIT, State.CONNECT]):
		_lose("Conexão encerrada. Confira o endereço e o convite.")
		return
	if state in [State.HOLD,State.BUILD] and _age > 240.0:
		_lose("O outro computador não concluiu o carregamento.")
		return
	if state in [State.VERIFY, State.CONNECT] and _age > 12.0:
		_lose("Sem resposta. Confira o IP, o código e a porta UDP %d." % PORT)
		return
	for i in mini(link.get_available_packet_count(), 32):
		var sender := link.get_packet_peer()
		var data := link.get_packet()
		if sender != friend or data.is_empty() or data.size() > MAX_PACKET:
			continue
		_receive(data.get_string_from_ascii().split("|"))
		if link == null:
			return
	_clock -= dt


func _receive(a: PackedStringArray) -> void:
	if a.is_empty():
		return
	if state == State.VERIFY:
		if host:
			if a.size() != 3 or a[0] != "JOIN" or a[1] != PROTOCOL or a[2] != pin:
				link.disconnect_peer(friend, true)
				friend = 0
				state = State.WAIT
				problem = "Convite inválido. Aguardando outra conexão."
				return
			_send("ROOM|%s|%s|%s|%d|%d" % [PROTOCOL, event.id, country, duration, level])
		else:
			if a.size() != 6 or a[0] != "ROOM" or a[1] != PROTOCOL or not a[4].is_valid_int() or not a[5].is_valid_int():
				_lose("Versões de jogo incompatíveis.")
				return
			event = Roster.event(a[2])
			country = a[3]
			duration = int(a[4])
			level = int(a[5])
			if event.is_empty() or DB.ordem.find_custom(func(c: Dictionary) -> bool: return c.cod == country) < 0 or duration not in [0,1,2,3] or level not in [0,1,2]:
				_lose("A sala usa uma prova ou regra desconhecida.")
				return
		state = State.LOBBY
		problem = ""
		return
	if a.size() < 2 or a[1] != str(round_id):
		return
	match a[0]:
		"READY":
			if state == State.LOBBY or (state == State.FINISH and match_data.complete()):
				rival_ready = true
				_try_launch()
		"START":
			if not host and ready and rival_ready and a.size() == 3 and a[2].is_valid_int() and int(a[2]) > 0 and int(a[2]) <= 2147483647:
				_begin(int(a[2]))
		"LOADED":
			if state in [State.BUILD, State.HOLD]:
				rival_loaded = true
				_barrier()
		"GO":
			if not host and state == State.HOLD:
				state = State.PLAY
		"LIVE":
			if state in [State.PLAY, State.FINISH] and match_data.ledger[1 if host else 0].is_empty() and a.size() == 5 and a[3].is_valid_int() and a[4].is_valid_int():
				var x := clampi(int(a[3]), 0, 99999)
				var y := clampi(int(a[4]), 0, 99999)
				match a[2]:
					"score": remote_info = "%d × %d" % [x, y]
					"meters": remote_info = "%.1f m" % (x * 0.1)
					"time": remote_info = "%d:%02d" % [x / 60, x % 60]
					"pause": remote_info = "em pausa"
		"RESULT":
			if state in [State.PLAY, State.FINISH]:
				_result(a)


func confirm() -> void:
	if ready or not (state == State.LOBBY or (state == State.FINISH and match_data.complete())):
		return
	ready = true
	_send("READY|%d" % round_id)
	_try_launch()


func _try_launch() -> void:
	if host and ready and rival_ready:
		var next_seed := randi_range(1, 2147483647)
		_send("START|%d|%d" % [round_id, next_seed])
		_begin(next_seed)


func _begin(sd: int) -> void:
	_reset_round()
	_age = 0.0
	round_id += 1
	draw_seed = sd
	launch = true
	state = State.BUILD
	match_data.begin(event, [], level, 1.0)


func loaded() -> void:
	if state != State.BUILD:
		return
	launch = false
	state = State.HOLD
	_send("LOADED|%d" % round_id)
	_barrier()


func _barrier() -> void:
	if host and state == State.HOLD and rival_loaded:
		_send("GO|%d" % round_id)
		state = State.PLAY


func pulse(kind: String, x: int, y := 0) -> void:
	if _clock <= 0.0 and state == State.PLAY:
		_clock = 0.2
		_send("LIVE|%d|%s|%d|%d" % [round_id, kind, x, y], true)


func finish(rows: Array, games: Array) -> void:
	if state != State.PLAY:
		return
	state = State.FINISH
	match_data.turn = 0 if host else 1
	match_data.record(rows, games)
	var item: Dictionary = match_data.ledger[match_data.turn]
	var score := float(item.score) if item.valid else 0.0
	# Ambos comparam exatamente o mesmo valor e texto, inclusive em empates.
	item.score = float("%.9f" % score)
	item.text = item.text.left(32)
	while item.text.to_utf8_buffer().size() > 64:
		item.text = item.text.left(-1)
	_send("RESULT|%d|%d|%d|%.9f|%d|%s" % [round_id, int(item.valid), item.place, score, item.wins, item.text.to_utf8_buffer().hex_encode()])


func _result(a: PackedStringArray) -> void:
	var seat := 1 if host else 0
	if a.size() != 7 or not match_data.ledger[seat].is_empty() or a[2] not in ["0","1"] or not a[3].is_valid_int() or not a[4].is_valid_float() or not a[5].is_valid_int():
		return
	var score := float(a[4])
	var place := int(a[3])
	if not is_finite(score) or absf(score) > 100000000.0 or place < (1 if a[2] == "1" else 0) or place > 4096 or a[6].length() > 144 or a[6].length() % 2 != 0 or not a[6].is_valid_hex_number(false):
		return
	var label := a[6].hex_decode().get_string_from_utf8().strip_edges().left(50)
	if label.contains("\n") or label.contains("\r") or label.is_empty():
		return
	match_data.submit(seat, {"valid":a[2] == "1", "place":place, "score":score if match_data.by_mark else float(1 - place), "wins":clampi(int(a[5]), 0, 64), "text":label})
	remote_info = "concluiu"
