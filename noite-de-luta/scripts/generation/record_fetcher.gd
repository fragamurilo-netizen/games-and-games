extends Node
## Ficha pública consultada a pedido do jogador. O site às vezes devolve uma
## página de verificação em vez dos dados. Nesse caso usamos as mesmas tabelas
## públicas de tools/ufc_sample.py. O espelho não informa o cartel de outras ligas.
## As lutas vão da mais antiga à mais nova. Nunca escrever em Fighter ou no save.

const SITE := "https://www.ufcstats.com"
const MIRROR := "https://raw.githubusercontent.com/Greco1899/scrape_ufc_stats/master/ufc_"
const CACHE := "user://ufcstats_v1/"
const TTL := 7200
const TABLES := {
	"fighter_tott": ["FIGHTER,HEIGHT,WEIGHT,REACH,STANCE,DOB,URL", 1048576],
	"fighter_details": ["FIRST,LAST,NICKNAME,URL", 1048576],
	"event_details": ["EVENT,URL,DATE,LOCATION", 524288],
	"fight_results": ["EVENT,BOUT,OUTCOME,WEIGHTCLASS,METHOD,ROUND,TIME,TIME FORMAT,REFEREE,DETAILS,URL", 4194304],
	"fight_stats": ["EVENT,BOUT,ROUND,FIGHTER,KD,SIG.STR.,SIG.STR. %,TOTAL STR.,TD,TD %,SUB.ATT,REV.,CTRL,HEAD,BODY,LEG,DISTANCE,CLINCH,GROUND", 12582912],
}
## Nomes de competição que ainda divergem do nome da ficha no espelho.
## Não vincular por semelhança textual.
# edicao_loja: inicio
const ALIASES := {
	"Patricio Pitbull":"Patricio Freire", "Waldo Cortes Acosta":"Waldo Cortes-Acosta",
	"Michael Aswell Jr.":"Michael Aswell", "Cam Nelson":"Cameron Nelson", "Nick Galanti":"Nicholas Galanti",
	"Joe Kropschot":"Joseph Kropschot", "Muhammad Saidov":"Muhammad Said", "Hector Santiago":"Hector de Sousa Santiago",
	"Sean King III":"Sean King", "Levi Rodrigues Jr.":"Levi Rodrigues", "Ben Johnston":"Benjamin Donovan Johnston",
	"Ilimbek Akylbek":"Ilimbek Akylbek Uulu", "Mahammadali Osmanli":"Mehemmedeli Osmanli",
	"Tina Black":"Valesca Machado", "Jose Souza":"Jose Henrique", "Rafael Cerquiera":"Rafael Cerqueira",
	"YiSak Lee":"Yi Sak Lee", "Kai Kamaka III":"Kai Kamaka", "Zach Reese":"Zachary Reese",
}
# edicao_loja: fim
const MONTHS := ["jan","feb","mar","apr","may","jun","jul","aug","sep","oct","nov","dec"]
const RESULTS := {"W":"V","L":"D","D":"E","NC":"N","WIN":"V","LOSS":"D","DRAW":"E"}
const KEYS := ["kd","sig","td","sub","opp_kd","opp_sig","opp_td","opp_sub","sig_att","td_att","opp_sig_att","opp_td_att","leg","leg_att","ctrl","s"]
var last_error := ""
var _busy := false
var _blocked := false
var _request: HTTPRequest
var _generation := 0


## Aceitar apenas o identificador ou um link de ficha. Mesmo os links
## antigos com http são reconstruídos no host HTTPS fixo.
static func fighter_id(text: String) -> String:
	var key := text.strip_edges().to_lower()
	if key.length() > 192:
		return ""
	if key.begins_with("http://") or key.begins_with("https://"):
		key = key.split("://", true, 1)[1].trim_prefix("www.")
		if not key.begins_with("ufcstats.com/fighter-details/") and not key.begins_with("ufcstats.com:443/fighter-details/"):
			return ""
		key = key.get_slice("?",0).get_slice("#",0).trim_suffix("/").trim_prefix(key.get_slice("/",0) + "/fighter-details/")
	return key if key.length() == 16 and key.is_valid_hex_number(false) and not key.begins_with("-") and not key.begins_with("+") else ""


func cancel() -> void:
	_generation += 1
	if is_instance_valid(_request):
		_request.cancel_request()
		_request.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())


func _exit_tree() -> void:
	cancel()


func fetch(id_or_url: String) -> Dictionary:
	if _busy:
		last_error = "busy"
		return {}
	var id := fighter_id(id_or_url)
	if id == "":
		last_error = "invalid"
		return {}
	_busy = true
	var stamp := _generation
	var data := {}
	if not _blocked:
		var page := await _html("/fighter-details/" + id)
		data = parse_profile(page, id)
	if data.is_empty() and stamp == _generation:
		data = await _mirror_profile(id, stamp)
	_busy = false
	if stamp != _generation:
		last_error = "cancelled"
		return {}
	if not data.is_empty():
		last_error = ""
	return data


func search(query: String) -> Array:
	if _busy:
		last_error = "busy"
		return []
	var term := query.strip_edges()
	for alias: String in ALIASES:
		if RealPhotos.slug(alias,"") == RealPhotos.slug(term,""):
			term = ALIASES[alias]
			break
	if term.length() > 90 or RealPhotos.slug(term, "").length() < 2:
		last_error = "invalid"
		return []
	_busy = true
	var stamp := _generation
	var found := []
	if not _blocked:
		var page := await _html("/statistics/fighters?query=" + term.uri_encode() + "&page=all")
		found = parse_search(page, term)
	if found.is_empty() and stamp == _generation:
		var index := await _profiles(stamp)
		if not index.is_empty():
			found = _rank(index.values(), term)
			last_error = "not_found" if found.is_empty() else ""
	_busy = false
	if stamp != _generation:
		last_error = "cancelled"
		return []
	if not found.is_empty():
		last_error = ""
	return found


## Nunca seguir redirecionamento para outro host, nem filtrar conteúdo
## executando JavaScript. Os únicos destinos são SITE e MIRROR.
static func _status(result: int, code: int) -> String:
	if result == HTTPRequest.RESULT_TIMEOUT:
		return "timeout"
	if code >= 300 or result == HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED:
		return "http"
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return "network"
	return ""


func _download(url: String, limit: int, seconds: float) -> PackedByteArray:
	last_error = ""
	if Edition.store or not is_inside_tree():
		last_error = "network"
		return PackedByteArray()
	var req := HTTPRequest.new()
	_request = req
	req.max_redirects = 0
	req.body_size_limit = limit
	req.use_threads = true
	req.timeout = seconds
	add_child(req)
	var proxy := OS.get_environment("HTTPS_PROXY").trim_prefix("http://").trim_suffix("/")
	if proxy.count(":") == 1 and proxy.get_slice(":",1).is_valid_int() and "@" not in proxy:
		req.set_https_proxy(proxy.get_slice(":",0), int(proxy.get_slice(":",1)))
	var buf := PackedByteArray()
	if req.request(url, ["User-Agent: CagePulse-MMA/" + str(ProjectSettings.get_setting("application/config/version")), "Accept-Language: en-US"]) == OK:
		var reply: Array = await req.request_completed
		last_error = _status(int(reply[0]),int(reply[1]))
		if last_error == "":
			buf = reply[3]
			if buf.is_empty():
				last_error = "format"
	else:
		last_error = "network"
	_request = null
	req.queue_free()
	return buf


func _html(path: String) -> String:
	var body := await _download(SITE + path, 2097152, 7.0)
	var page := body.get_string_from_utf8()
	_blocked = "Checking your browser" in page or "requires JavaScript" in page
	return "" if _blocked else page


## Só entram no cache respostas completas com o cabeçalho conhecido.
## Limite por tabela, nomes fixos e escrita por troca de arquivo.
func _table(key: String) -> FileAccess:
	var path := CACHE + key + ".csv"
	if FileAccess.file_exists(path):
		var age := int(Time.get_unix_time_from_system()) - FileAccess.get_modified_time(path)
		if age >= 0 and age < TTL:
			var old := FileAccess.open(path, FileAccess.READ)
			if old and old.get_length() <= int(TABLES[key][1]) and old.get_line() == TABLES[key][0]:
				return old
	var buf := await _download(MIRROR + key + ".csv", int(TABLES[key][1]), 21.0)
	if buf.is_empty():
		return null
	last_error = "format"
	var newline := buf.find(10)
	if newline <= 0 or newline > 220 or buf.slice(0,newline).get_string_from_ascii().trim_suffix("\r") != TABLES[key][0]:
		return null
	if buf[-1] != 10 or DirAccess.make_dir_recursive_absolute(CACHE) != OK:
		return null
	var temp := path + "." + str(get_instance_id()) + ".tmp"
	var out := FileAccess.open(temp, FileAccess.WRITE)
	if not out:
		return null
	var saved := out.store_buffer(buf)
	out.close()
	if not saved or DirAccess.rename_absolute(temp, path) != OK:
		DirAccess.remove_absolute(temp)
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file:
		file.get_line()
		last_error = ""
	return file


static func _date(s: String) -> String:
	var parts := s.replace(",","").replace(".","").split(" ",false)
	if parts.size() != 3 or not parts[1].is_valid_int() or not parts[2].is_valid_int():
		return ""
	var month := MONTHS.find(parts[0].left(3).to_lower()) + 1
	var year := int(parts[2])
	var day := int(parts[1])
	if month < 1 or year < 1900 or year > 2200 or day < 1 or day > 31:
		return ""
	var leap := year % 4 == 0 and (year % 100 != 0 or year % 400 == 0)
	if day > [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month-1]:
		return ""
	return "%04d-%02d-%02d" % [year,month,day]


static func _measures(out: Dictionary, height: String, weight: String, reach: String, stance: String, dob: String) -> void:
	var feet := height.replace('"','').split("'")
	if feet.size() == 2 and feet[0].is_valid_int() and feet[1].strip_edges().is_valid_int():
		var cm := roundi((int(feet[0])*12 + int(feet[1])) * 2.54)
		if cm in range(110,251):
			out.height_cm = cm
	var lbs := weight.get_slice(" ",0)
	if lbs.is_valid_float() and float(lbs) > 40.0 and float(lbs) < 750.0:
		out.weight_kg = snappedf(float(lbs) * 0.45359237, 0.1)
	var inches := reach.trim_suffix('"')
	if inches.is_valid_float() and float(inches) > 32.0 and float(inches) < 110.0:
		out.reach_cm = roundi(float(inches) * 2.54)
	if stance not in ["--",""]:
		out.stance = stance.left(30)
	var date := _date(dob)
	if date != "":
		out.dob = date


static func _rank(rows: Array, term: String) -> Array:
	var query := RealPhotos.slug(term, "")
	var exact := []
	var prefix := []
	var partial := []
	for row: Dictionary in rows:
		var title := RealPhotos.slug(row.name, "")
		if title == query:
			exact.append(row)
		elif title.begins_with(query) or title.ends_with("-" + query):
			prefix.append(row)
		elif query in title or query in RealPhotos.slug(row.get("nickname",""), ""):
			partial.append(row)
	return (exact + prefix + partial).slice(0,40)


func _profiles(stamp: int) -> Dictionary:
	var file := await _table("fighter_tott")
	if not file or stamp != _generation:
		return {}
	var index := {}
	var budget := Time.get_ticks_usec()
	while not file.eof_reached():
		if Time.get_ticks_usec() - budget > 5500:
			await get_tree().process_frame
			if stamp != _generation:
				return {}
			budget = Time.get_ticks_usec()
		var fields := file.get_csv_line()
		if fields.size() != 7 or fields[0].strip_edges().is_empty():
			continue
		var id := fighter_id(fields[6])
		if id == "":
			continue
		var row := {"name":fields[0].strip_edges().left(110),"nickname":"","id":id,"source":"mirror"}
		_measures(row,fields[1],fields[2],fields[3],fields[4],fields[5])
		index[id] = row
	if index.is_empty():
		last_error = "format"
		return {}
	var aliases := await _table("fighter_details")
	if aliases:
		while not aliases.eof_reached():
			if Time.get_ticks_usec() - budget > 5500:
				await get_tree().process_frame
				if stamp != _generation:
					return {}
				budget = Time.get_ticks_usec()
			var line := aliases.get_csv_line()
			if line.size() == 4:
				var id := line[3].get_file()
				if index.has(id):
					index[id].nickname = line[2].strip_edges().left(80)
	return index


static func _method(value: String) -> String:
	var m := value.to_upper()
	if m.begins_with("SUB"):
		return "FIN"
	if "DEC" in m:
		return "DEC"
	if "KO" in m:
		return "KO/TKO"
	return {"OVERTURNED":"Revertida","CNC":"Interrupção","COULD NOT CONTINUE":"Interrupção","DQ":"Desclassificação"}.get(m, value.left(50))


static func _clock(time: String) -> int:
	var parts := time.split(":")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or parts[1].length() != 2:
		return -1
	var m := int(parts[0])
	var s := int(parts[1])
	return m*60 + s if m >= 0 and m < 120 and s >= 0 and s < 60 else -1


static func _seconds(round_no: int, time: String, format: String) -> int:
	var total := _clock(time)
	if total < 0 or round_no < 1:
		return -1
	var minutes := format.get_slice("(",1).trim_suffix(")").split("-")
	for i in round_no - 1:
		if i >= minutes.size() or not minutes[i].is_valid_int():
			return -1
		total += int(minutes[i]) * 60
	return total


## O CSV não identifica cada atleta na luta. Para os dois homônimos
## do elenco, usar categorias e confrontos confirmados. Não adivinhar
## a identidade de outros atletas quando o nome não é único.
static func _same_person(id: String, division: String, fight_id: String) -> bool:
	match id:
		"294aa73dbf37d281":
			return division == "Flyweight Bout" or fight_id == "57ff0eb2351979c4"
		"12ebd7d157e91701":
			return division == "Middleweight Bout"
		"52ef95b5860fb28c":
			return division == "Featherweight Bout" or fight_id == "54de03e04f571735"
	return false


static func _finish(row: Dictionary, history: Array) -> Dictionary:
	var recent := []
	var totals := {}
	var complete := {}
	var form := ""
	# Ordem do site e dos CSVs é decrescente. Conservar a ordem dos
	# combates disputados num só evento, inclusive em torneios antigos.
	history.reverse()
	for bout: Dictionary in history:
		var result := String(bout.result)
		var method := String(bout.method)
		form += result
		recent.append([bout.date, result, bout.opponent, method, bout.round, bout.time, bout.event])
		if result in ["V","D"] and method in ["DEC","KO/TKO","FIN"]:
			var code := ("ko" if method == "KO/TKO" else ("sub" if method == "FIN" else "dec")) + ("_w" if result == "V" else "_l")
			row[code] = int(row.get(code,0)) + 1
		for key: String in KEYS:
			if not bout.has(key):
				complete[key] = false
			else:
				totals[key] = int(totals.get(key,0)) + int(bout[key])
	for key: String in totals:
		if complete.get(key,true):
			row[key] = totals[key]
	var metrics: Dictionary = row.get("metrics", {})
	if int(row.get("s",0)) > 0:
		for pair in [["slpm","sig",60.0],["sapm","opp_sig",60.0],["td_avg","td",900.0],["sub_avg","sub",900.0]]:
			if row.has(pair[1]):
				metrics[pair[0]] = float(row[pair[1]]) * float(pair[2]) / int(row.s)
		for pair in [["str_acc","sig"],["str_def","opp_sig"],["td_acc","td"],["td_def","opp_td"]]:
			var count := int(row.get(pair[1] + "_att",0))
			if count > 0 and row.has(pair[1]):
				var rate := float(row[pair[1]]) / count
				metrics[pair[0]] = 1.0 - rate if pair[0].ends_with("_def") else rate
	row.metrics = metrics
	row.form = form.right(5)
	row.history = history
	row.recent = recent
	row.n = history.size()
	row.last = history[-1].date if not history.is_empty() else ""
	return row


func _mirror_profile(id: String, stamp: int) -> Dictionary:
	var profiles := await _profiles(stamp)
	if profiles.is_empty() or stamp != _generation:
		return {}
	if not profiles.has(id):
		last_error = "not_found"
		return {}
	var athlete: Dictionary = profiles[id]
	var name := String(athlete.name)
	var ids := {}
	for key: String in profiles:
		var other := String(profiles[key].name)
		ids[other] = "" if ids.has(other) else key
	var duplicate: bool = ids[name] == ""
	var spellings := [name]
	for alias: String in ALIASES:
		if ids.has(ALIASES[alias]) and not ids.has(alias):
			ids[alias] = ids[ALIASES[alias]]
			if ALIASES[alias] == name:
				spellings.append(alias)
	var events := await _table("event_details")
	if not events or stamp != _generation:
		return {}
	var dates := {}
	while not events.eof_reached():
		var row := events.get_csv_line()
		if row.size() == 4:
			dates[row[0].strip_edges()] = _date(row[2].strip_edges())
	for card in ["Lopes vs. Silva","Grasso vs. Shevchenko 2"]:
		if dates.has("Noche UFC: " + card):
			dates["UFC Fight Night: " + card] = dates["Noche UFC: " + card]
	var results := await _table("fight_results")
	if not results or stamp != _generation:
		return {}
	var bouts := {}
	var history := []
	var seen := {}
	var budget := Time.get_ticks_usec()
	while not results.eof_reached():
		if Time.get_ticks_usec() - budget > 5500:
			await get_tree().process_frame
			if stamp != _generation:
				return {}
			budget = Time.get_ticks_usec()
		var fields := results.get_csv_line()
		if fields.size() != 11 or (name not in fields[1] and (spellings.size() < 2 or spellings[1] not in fields[1])):
			continue
		var names := fields[1].strip_edges().split(" vs. ")
		var sides := fields[2].strip_edges().split("/")
		var side := names.find(name)
		if side < 0 and spellings.size() == 2:
			side = names.find(spellings[1])
		if names.size() != 2 or sides.size() != 2 or side < 0:
			continue
		var event := fields[0].strip_edges()
		var fight_id := fields[10].strip_edges().get_file()
		if fight_id in seen or not RESULTS.has(sides[side]) or not fields[5].is_valid_int():
			continue
		if duplicate and not _same_person(id, fields[3].strip_edges(),fight_id):
			continue
		var rival := names[1-side]
		var bout := {"date":dates.get(event,""),"event":event.left(160),"opponent":rival.left(110),
			"opponent_id":ids.get(rival,""),"fight_id":fight_id.left(16),"result":RESULTS[sides[side]],
			"method":_method(fields[4].strip_edges()),"detail":fields[9].strip_edges().left(256),
			"round":int(fields[5]),"time":fields[6].strip_edges().left(8),"division":fields[3].strip_edges().left(80)}
		var duration := _seconds(bout.round,bout.time,fields[7].strip_edges())
		if duration >= 0:
			bout.s = duration
		seen[fight_id] = true
		history.append(bout)
		bouts[event + "\n" + fields[1].strip_edges()] = bout
	if history.is_empty():
		last_error = "ambiguous" if duplicate else "not_found"
		return {}
	var stats := await _table("fight_stats")
	if stamp != _generation:
		return {}
	if stats:
		await _rounds(stats, spellings, bouts, stamp)
	return _finish(athlete, history)


## Os totais de cada combate só entram após conferir todas as linhas dos
## dois atletas. Ausência de estatística não equivale a zero tentativas.
func _rounds(file: FileAccess, spellings: Array, bouts: Dictionary, stamp: int) -> void:
	var counts := {}
	var seen := {}
	var budget := Time.get_ticks_usec()
	while not file.eof_reached():
		if Time.get_ticks_usec() - budget > 5500:
			await get_tree().process_frame
			if stamp != _generation:
				return
			budget = Time.get_ticks_usec()
		var row := file.get_csv_line()
		if row.size() != 19 or (spellings[0] not in row[1] and (spellings.size() < 2 or spellings[1] not in row[1])):
			continue
		var key := row[0].strip_edges() + "\n" + row[1].strip_edges()
		if not bouts.has(key):
			continue
		var bout: Dictionary = bouts[key]
		var who := row[3].strip_edges()
		if who not in spellings and who != bout.opponent:
			continue
		var no := row[2].trim_prefix("Round ").to_int()
		var prefix := "" if who in spellings else "opp_"
		var token := key + "\n" + prefix + str(no)
		if no < 1 or no > int(bout.round) or seen.has(token):
			continue
		seen[token] = true
		if not counts.has(key):
			counts[key] = {}
		var sums: Dictionary = counts[key]
		for pair in [["kd",4],["sub",10],["sig",5],["td",8],["leg",15],["ctrl",12]]:
			var field: String = pair[0]
			if prefix != "" and field in ["leg","ctrl"]:
				continue
			var value := row[pair[1]].strip_edges()
			var total_key := prefix + field
			if field == "ctrl":
				_sum_stat(sums,total_key,_clock(value))
			elif field in ["kd","sub"]:
				_sum_stat(sums,total_key,int(value) if value.is_valid_float() else -1)
			else:
				var values := value.split(" of ")
				if values.size() == 2 and values[0].is_valid_int() and values[1].is_valid_int():
					_sum_stat(sums,total_key,int(values[0]))
					_sum_stat(sums,total_key+"_att",int(values[1]))
	for key: String in counts:
		var bout: Dictionary = bouts[key]
		for field: String in counts[key]:
			var total: Vector2i = counts[key][field]
			if total.y == int(bout.round):
				bout[field] = total.x


static func _sum_stat(totals: Dictionary, key: String, count: int) -> void:
	if count >= 0 and count < 12000:
		totals[key] = totals.get(key,Vector2i.ZERO) + Vector2i(count,1)


static func _find(text: String, pattern: String) -> String:
	var item := RegEx.create_from_string("(?is)" + pattern).search(text)
	return item.get_string(1) if item else ""


static func _all(text: String, tag: String) -> Array[String]:
	var values: Array[String] = []
	var rx := RegEx.create_from_string("(?is)<" + tag + "(?:\\s[^>]*)?>(.*?)</" + tag + ">")
	for match_ in rx.search_all(text):
		values.append(match_.get_string(1))
	return values


static func _clean(html: String) -> String:
	var value := RegEx.create_from_string("<[^>]*>").sub(html," ",true)
	value = value.replace("&nbsp;"," ").replace("&#160;"," ").xml_unescape()
	return RegEx.create_from_string(r"\s+").sub(value," ",true).strip_edges()


static func _links(html: String) -> Array:
	var links := []
	var rx := RegEx.create_from_string(r"""(?is)<a\s[^>]*?href\s*=\s*["'][^"']*/fighter-details/([a-f0-9]{16})/?["'][^>]*>(.*?)</a>""")
	for item in rx.search_all(html):
		links.append([item.get_string(1).to_lower(), _clean(item.get_string(2)).left(110)])
	return links


static func parse_search(html: String, query: String) -> Array:
	var rows := []
	var seen := {}
	for block in _all(html, "tr"):
		var cols := _all(block, "td")
		if cols.size() < 10:
			continue
		var links := _links(block)
		if links.is_empty() or seen.has(links[0][0]):
			continue
		for i in cols.size():
			cols[i] = _clean(cols[i])
		var name := (cols[0] + " " + cols[1]).strip_edges().left(110)
		if name.is_empty():
			continue
		var row := {"id":links[0][0],"name":name,"nickname":cols[2].left(80),"source":"ufcstats"}
		seen[row.id] = true
		_measures(row,cols[3],cols[4],cols[5],cols[6],"")
		if cols[7].is_valid_int() and cols[8].is_valid_int() and cols[9].is_valid_int():
			row.merge({"wins":int(cols[7]),"losses":int(cols[8]),"draws":int(cols[9])})
		rows.append(row)
	return _rank(rows, query)


static func parse_profile(html: String, requested: String) -> Dictionary:
	var id := fighter_id(requested)
	if id.is_empty() or html.is_empty():
		return {}
	var name := _clean(_find(html,r"""<span[^>]*b-content__title-highlight[^>]*>(.*?)</span>"""))
	var record := _clean(_find(html,r"""<span[^>]*b-content__title-record[^>]*>(.*?)</span>"""))
	var score := RegEx.create_from_string(r"(?i)record:\s*(\d+)-(\d+)-(\d+)(?:\s*\((\d+)\s*NC\))?").search(record)
	if name.is_empty() or not score:
		return {}
	var nickname := _clean(_find(html,r"""<p[^>]*b-content__Nickname[^>]*>(.*?)</p>"""))
	var row := {"id":id,"source":"ufcstats","name":name.left(110),"nickname":nickname.left(80),"metrics":{},
		"wins":int(score.get_string(1)),"losses":int(score.get_string(2)),"draws":int(score.get_string(3)),
		"nc":int(score.get_string(4))}
	var info := {}
	for line in _all(html,"li"):
		var text := _clean(line)
		if ":" in text:
			var key := text.get_slice(":",0).to_lower().strip_edges().replace(".","").replace(" ","_")
			info[key] = text.get_slice(":",1).strip_edges()
	_measures(row,info.get("height",""),info.get("weight",""),info.get("reach",""),info.get("stance",""),info.get("dob",""))
	for key: String in ["slpm","sapm","str_acc","str_def","td_avg","td_acc","td_def","sub_avg"]:
		var raw := String(info.get(key,""))
		var value := raw.trim_suffix("%")
		if value.is_valid_float() and float(value) >= 0 and float(value) <= 100:
			if raw.ends_with("%") or key not in ["td_acc","td_def","str_acc","str_def"]:
				row.metrics[key] = float(value) / (100.0 if raw.ends_with("%") else 1.0)
	var history := []
	for block in _all(html,"tr"):
		var cols := _all(block,"td")
		if cols.is_empty():
			continue
		var outcome := _clean(cols[0]).to_upper()
		if not RESULTS.has(outcome):
			continue
		# Algumas fichas têm a luta futura no topo. Para as lutas
		# concluídas exigir que o ID consultado conste no próprio par.
		if cols.size() != 10:
			return {}
		var names := _links(cols[1])
		if names.size() != 2:
			return {}
		var side := 0 if names[0][0] == id else 1
		if names[side][0] != id:
			return {}
		var card := _all(cols[6],"p")
		var method := _all(cols[7],"p")
		if card.size() < 2 or method.is_empty():
			return {}
		var date := _date(_clean(card[1]))
		var round_no := _clean(cols[8])
		var time := _clean(cols[9])
		if date == "" or not round_no.is_valid_int() or _clock(time) < 0:
			return {}
		var bout := {"date":date,"result":RESULTS[outcome],"opponent":names[1-side][1],"opponent_id":names[1-side][0],
			"fight_id":_find(block,r"/fight-details/([a-f0-9]{16})"),"time":time,"round":int(round_no),
			"event":_clean(card[0]).left(160),"method":_method(_clean(method[0])),
			"detail":_clean(method[1]).left(256) if method.size() >= 2 else ""}
		for i in 4:
			var stat: String = ["kd","sig","td","sub"][i]
			var pair := _all(cols[2+i],"p")
			if pair.size() == 2:
				for j in 2:
					var val := _clean(pair[j])
					if val.is_valid_int():
						bout[stat if j == side else "opp_" + stat] = int(val)
		history.append(bout)
	if history.is_empty() and not "b-fight-details__table" in html:
		return {}
	return _finish(row, history)
