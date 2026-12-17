extends SceneTree
## godot --headless --path . --script res://tools/record_fetcher_probe.gd
## Com -- --online, consulta ainda duas páginas pela rede ou pelo cache local.

const Fetch := preload("res://scripts/generation/record_fetcher.gd")
const KEY := "0123456789abcdef"
const HEAD := """<h2><span class="b-content__title-highlight">Ana &amp; Luz</span>
<span class="b-content__title-record">Record: 11-2-1 (1 NC)</span></h2>
<p class="b-content__Nickname">Estrela</p>
<ul><li><i>Height:</i>5' 7"</li><li>Weight: 125 lbs.</li><li>Reach: 70"</li>
<li>Stance: Southpaw</li><li>DOB: Mar 04, 1995</li><li>SLpM: 4.2</li>
<li>SApM: 3.45</li><li>Str. Acc.: 57%</li><li>Str. Def.: 64%</li>
<li>TD Avg.: 2.7</li><li>TD Acc.: 42%</li><li>TD Def.: 70%</li>
<li>Sub. Avg.: 0.6</li></ul>"""
const FIGHT := """<tr class="b-fight-details__table-row">
<td><a href="http://ufcstats.com/fight-details/fedcba9876543210"><i>win</i></a></td>
<td>
<p><a href="http://ufcstats.com/fighter-details/0123456789abcdef">Ana &amp; Luz</a></p>
<p><a href="http://ufcstats.com/fighter-details/1111111111111111">Dora Reis</a></p></td>
<td><p>1</p><p>0</p></td><td><p>54</p><p>39</p></td><td><p>2</p><p>1</p></td><td><p>1</p><p>0</p></td>
<td><p><a>Copa Nacional</a></p><p>Feb. 25, 2026</p></td>
<td><p>SUB</p><p>Armbar</p></td><td><p>3</p></td><td><p>3:25</p></td>
</tr>"""
## Exercita a troca de origem sem enviar dados pela rede nem tocar no
## cache do jogador. Inclui vírgulas e aspas com o escape do CSV real.
class Fixture extends Fetch:
	var fail := ""
	var filename := ""
	var tables := {
		"fighter_tott":"""Ana Luz,5' 7,125 lbs.,--,Southpaw,"Mar 04, 1995",http://ufcstats.com/fighter-details/0123456789abcdef""",
		"fighter_details":"Ana,Luz,Estrela,http://ufcstats.com/fighter-details/0123456789abcdef",
		"event_details":'Copa,http://ufcstats.com/event-details/1111111111111111,"February 25, 2026",Brasil',
		"fight_results":'Copa,Dora Reis vs. Ana Luz,L/W,Flyweight Bout,Submission,1,2:00,1 Rnd (5),Juiz,"Armbar, guard",http://ufcstats.com/fight-details/2222222222222222',
		"fight_stats":"""Copa,Dora Reis vs. Ana Luz,Round 1,Ana Luz,0,10 of 20,50%,12 of 22,1 of 2,50%,1,0,0:45,2 of 6,4 of 7,4 of 7,--,--,--
Copa,Dora Reis vs. Ana Luz,Round 1,Dora Reis,0,3 of 10,30%,5 of 12,1 of 4,25%,0,0,0:20,2 of 6,1 of 3,0 of 1,--,--,--"""
	}

	func _download(_url: String, _limit: int, _seconds: float) -> PackedByteArray:
		return "Checking your browser".to_utf8_buffer()

	func _table(key: String) -> FileAccess:
		if key == fail:
			last_error = "timeout"
			return null
		filename = "user://table_%d.tmp" % get_instance_id()
		var out := FileAccess.open(filename, FileAccess.WRITE)
		out.store_line(tables[key])
		out.close()
		return FileAccess.open(filename, FileAccess.READ)


var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falhou ",label)


func _initialize() -> void:
	call_deferred("_run")


func _parse() -> void:
	for input: String in [KEY, KEY.to_upper(), "http://ufcstats.com/fighter-details/" + KEY + "/",
			"https://www.ufcstats.com:443/fighter-details/" + KEY + "?utm=x#bio"]:
		_check(Fetch.fighter_id(input) == KEY, "ID válido")
	for input: String in ["", "a", "../" + KEY, "zzzzzzzzzzzzzzzz","-123456789abcde0",
			"https://ufcstats.com.outro.com/fighter-details/" + KEY,
			"https://ufcstats.com@outro.com/fighter-details/" + KEY,
			"https://ufcstats.com/fighter-details/../" + KEY]:
		_check(Fetch.fighter_id(input) == "", "entrada inválida " + input)
	for code in [301,302,303,307,308,404,503]:
		_check(Fetch._status(HTTPRequest.RESULT_SUCCESS, code) == "http", "HTTP " + str(code))
	_check(Fetch._status(HTTPRequest.RESULT_REDIRECT_LIMIT_REACHED,0) == "http", "redirecionamento")
	_check(Fetch._status(HTTPRequest.RESULT_TIMEOUT,0) == "timeout", "tempo esgotado")
	_check(Fetch._status(HTTPRequest.RESULT_CANT_CONNECT,0) == "network", "sem conexão")
	_check(Fetch.parse_profile("Checking your browser",KEY).is_empty(), "página incompleta")
	_check(Fetch.parse_profile(HEAD+FIGHT,"3333333333333333").is_empty(), "identidade alheia")
	_check(Fetch._date("Feb. 29, 2025") == "" and Fetch._date("Feb 29, 2024") == "2024-02-29", "datas civis")
	_check(Fetch._seconds(2,"2:14","1 Rnd + OT (12-3)") == 854 and Fetch._clock("2:60") == -1, "tempo de luta")
	var old := FIGHT.replace("win","loss").replace("SUB","U-DEC").replace("2026","2025")
	var profile := Fetch.parse_profile(HEAD + FIGHT + old, KEY)
	_check(not profile.is_empty(), "HTML de atleta")
	if not profile.is_empty():
		_check(profile.name == "Ana & Luz" and profile.nickname == "Estrela" and profile.wins == 11 and profile.nc == 1,"identificação")
		_check(profile.height_cm == 170 and profile.reach_cm == 178 and profile.dob == "1995-03-04", "medidas")
		_check(profile.form == "DV" and profile.history[0].method == "DEC" and profile.sub_w == 1, "cronologia")
		_check(profile.recent[-1] == ["2026-02-25","V","Dora Reis","FIN",3,"3:25","Copa Nacional"], "histórico")
		_check(profile.sig == 108 and profile.opp_sig == 78 and profile.td == 4 and profile.opp_td == 2, "totais")
		_check(not profile.has("sig_att") and not profile.has("s"), "tentativas e tempo de origem ausentes")
		_check(profile.metrics == {"slpm":4.2,"sapm":3.45,"td_avg":2.7,"sub_avg":0.6,"str_acc":0.57,"str_def":0.64,"td_acc":0.42,"td_def":0.70}, "unidades")
	var search := Fetch.parse_search("""<tr><td><a href="/fighter-details/0123456789abcdef">Ana</a></td><td>Luz</td>
<td>Estrela</td><td>5' 7"</td><td>125 lbs.</td><td>70"</td><td>Southpaw</td><td>11</td><td>2</td><td>1</td></tr>""", "Aná Luz")
	_check(search.size() == 1 and search[0].id == KEY and search[0].losses == 2, "índice")


func _tables() -> void:
	var node := Fixture.new()
	root.add_child(node)
	var rows := await node.search("Estrela")
	_check(rows.size() == 1 and rows[0].name == "Ana Luz", "busca por apelido")
	var data := await node.fetch(KEY)
	_check(data.get("n",0) == 1 and data.source == "mirror", "página de verificação")
	if not data.is_empty():
		_check(not data.has("wins") and data.sig == 10 and data.opp_sig == 3 and data.s == 120 and data.ctrl == 45,"totais por round")
		_check(data.metrics.slpm == 5.0 and data.metrics.td_avg == 7.5 and data.metrics.str_def == 0.7 and data.metrics.td_def == 0.75,"médias por minuto e 15 min")
		_check(data.history[0].detail == "Armbar, guard" and data.form == "V" and data.history[0].opponent == "Dora Reis","linha do segundo competidor")
	node.fail = "fight_stats"
	var partial := await node.fetch(KEY)
	_check(partial.get("n",0) == 1 and not partial.has("sig"), "histórico sem números inventados")
	node.fail = "fight_results"
	var failed := await node.fetch(KEY)
	_check(failed.is_empty() and node.last_error == "timeout","falha de download")
	DirAccess.remove_absolute(node.filename)
	node.queue_free()


func _run() -> void:
	_parse()
	await _tables()
	var node := Fetch.new()
	root.add_child(node)
	var bad := await node.fetch("sem-id")
	_check(bad.is_empty() and node.last_error == "invalid", "ID inválido sem consulta")
	if "--online" in OS.get_cmdline_user_args():
		var rows := await node.search("Charles Oliveira")
		_check(not rows.is_empty(), "busca online " + node.last_error)
		if not rows.is_empty():
			_check(rows[0].id == "07225ba28ae309b6","identidade pesquisada")
			var data := await node.fetch(rows[0].id)
			_check(not data.is_empty(), "ficha online " + node.last_error)
			if not data.is_empty():
				_check(data.n > 30 and data.n == data.history.size() and data.n == data.recent.size(), "histórico completo")
				_check(data.metrics.get("slpm",0) > 0.0 and data.metrics.get("td_avg",0) > 0.0,"estatísticas de carreira")
				_check(data.metrics.get("str_acc",2.0) <= 1.0 and data.metrics.get("td_def",2.0) <= 1.0,"proporções")
				print(data.name, " · ", data.source, " · ",data.n," lutas · ", data.last)
	node.queue_free()
	print("Consulta de cartel · falhas ",failures)
	quit(1 if failures else 0)
