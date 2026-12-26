extends Node
## Opcional e desligado: pede a um servidor local compatível com OpenAI que reescreva a fala já escolhida pelo
## gerador. Só aceita a própria máquina. Se demorar, falhar ou responder mal, vale a fala original.

const TIMEOUT := 6.0
const MAX_CACHE := 400
const MAX_BUSY := 3

var enabled := false
var url := "http://127.0.0.1:11434/v1/chat/completions"
var model := "llama3.2"
var cache: Dictionary = {}
var fails := 0                  # três falhas seguidas pausam as chamadas por um tempo
var paused_until := 0
var busy := 0


static func is_local(u: String) -> bool:
	var r := RegEx.new()
	r.compile("^http://(127\\.0\\.0\\.1|localhost|\\[::1\\])(:\\d{1,5})?(/[^\\s@]*)?$")
	return r.search(u) != null


func configure(on: bool, server := "", model_name := "") -> bool:
	if server != "":
		if not is_local(server):
			push_warning("fala: servidor recusado, só vale a própria máquina")
			enabled = false
			return false
		url = server
	if model_name != "":
		model = model_name
	enabled = on
	fails = 0
	paused_until = 0
	return true


func refine(move: String, ctx: Dictionary, base_line: String, cb: Callable) -> void:
	## Chama cb(texto) uma única vez, sempre. Sem servidor, devolve base_line na hora.
	var key := (move + "|" + base_line).hash()
	if cache.has(key):
		cb.call(cache[key])
		return
	if not enabled or base_line == "" or not is_inside_tree() or not is_local(url) or busy >= MAX_BUSY or Time.get_ticks_msec() < paused_until:
		cb.call(base_line)
		return
	var rq := HTTPRequest.new()
	rq.timeout = TIMEOUT
	rq.max_redirects = 0
	rq.body_size_limit = 65536
	add_child(rq)
	busy += 1
	rq.request_completed.connect(func(res: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		var out := ""
		if res == HTTPRequest.RESULT_SUCCESS and code == 200:
			out = clean(body.get_string_from_utf8(), base_line)
		_done(rq, key, out, base_line, cb))
	var err := rq.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(payload(move, ctx, base_line)))
	if err != OK:
		_done(rq, key, "", base_line, cb)


func _done(rq: HTTPRequest, key: int, out: String, base_line: String, cb: Callable) -> void:
	busy -= 1
	rq.queue_free()
	if out == "":
		fails += 1
		if fails >= 3:
			paused_until = Time.get_ticks_msec() + 60000
			fails = 0
		out = base_line
	else:
		fails = 0
		if cache.size() >= MAX_CACHE:
			cache.erase(cache.keys()[0])
		cache[key] = out
	if cb.is_valid():
		cb.call(out)


func payload(move: String, ctx: Dictionary, base_line: String) -> Dictionary:
	var a: Variant = ctx.get("a")
	var who := ""
	if a != null:
		who = "%s, %s, de %s. " % [a.get("apelido"), a.get("profissao"), a.get("cidade")]
	return {"model": model, "temperature": 0.8, "max_tokens": 70, "stream": false, "messages": [
		{"role": "system", "content": "Você reescreve UMA fala de um participante adulto de um reality show brasileiro. Português falado, curto, natural, no máximo 22 palavras. Mantenha o sentido, os nomes e a intenção. Nada explícito, nenhuma pessoa ou marca real. Responda só com a fala, sem aspas."},
		{"role": "user", "content": "Quem fala: %sIntenção: %s. Fala: %s" % [who, move, base_line]}]}


static func clean(body: String, base_line: String) -> String:
	## Texto utilizável da resposta, ou "" quando não serve.
	var j := JSON.new()
	if j.parse(body) != OK or not j.data is Dictionary:
		return ""
	var ch: Variant = j.data.get("choices", [])
	if not ch is Array or ch.is_empty() or not ch[0] is Dictionary:
		return ""
	var msg: Variant = ch[0].get("message", {})
	if not msg is Dictionary:
		return ""
	var t := str(msg.get("content", "")).strip_edges().get_slice("\n", 0).trim_prefix("\"").trim_suffix("\"").strip_edges()
	var n := t.count(" ") + 1
	if t.length() < 2 or n > 30 or n > base_line.count(" ") * 3 + 8 or t.contains("{") or t.contains("<") or t.contains("http"):
		return ""
	return t
