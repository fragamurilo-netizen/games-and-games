extends Node

const Pack = preload("res://scripts/reality/pack.gd")
signal changed(message: String)
var pid := -1
var endpoint := ""
var token := ""
var online := false
var _until := 0
var _next := 0
var _probe: HTTPRequest


func _ready() -> void:
	set_process(false)


func launch() -> bool:
	stop()
	if not Pack.has_model(): return false
	var socket := TCPServer.new()
	if socket.listen(0, "127.0.0.1") != OK: return false
	var port := str(socket.get_local_port())
	socket.stop()
	endpoint = "http://127.0.0.1:" + port
	token = Crypto.new().generate_random_bytes(24).hex_encode()
	var count := str(clampi(OS.get_processor_count() - 2, 2, 6))
	pid = OS.create_process(Pack.server(), ["-m", Pack.root().path_join(Pack.MODEL % 1),
		"--alias", "vigiados", "--host", "127.0.0.1", "--port", port, "--api-key", token,
		"--no-webui", "--no-slots", "--no-warmup", "--offline", "--no-mmproj", "--log-disable",
		"-c", "2048", "-t", count, "-np", "1", "-ngl", "0"])
	if pid <= 0: return false
	_until = Time.get_ticks_msec() + 120000
	_next = 0
	set_process(true)
	changed.emit("Carregando Qwen 7B no computador…")
	return true


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	if now < _next: return
	_next = now + (3000 if online else 650)
	if not OS.is_process_running(pid) or (not online and now >= _until):
		stop()
		changed.emit("Qwen indisponível. Diálogos do jogo ativos.")
		return
	if online or _probe != null: return
	var check := HTTPRequest.new()
	_probe = check
	check.timeout = 2.0
	check.max_redirects = 0
	check.body_size_limit = 16384
	add_child(check)
	check.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
		if _probe != check: return
		check.queue_free()
		_probe = null
		if result == HTTPRequest.RESULT_SUCCESS and code == 200 and "vigiados" in data.get_string_from_utf8() and OS.is_process_running(pid):
			online = true
			changed.emit("Qwen 7B ativo  ·  Falas e chamadas de episódios"))
	if check.request(endpoint + "/v1/models", ["Authorization: Bearer " + token]) != OK:
		check.queue_free()
		_probe = null


func stop() -> void:
	set_process(false)
	if _probe != null:
		_probe.cancel_request()
		_probe.queue_free()
		_probe = null
	if pid > 0 and OS.is_process_running(pid): OS.kill(pid)
	pid = -1
	online = false
	token = ""
	endpoint = ""


func _exit_tree() -> void:
	stop()
