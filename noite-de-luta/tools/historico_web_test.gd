extends SceneTree
## Histórico pela internet (FightHistoryWeb, 3.48): lê as amostras de ESPN, Sherdog e Wikipedia
## (tests/web/, no formato que cada site publica), confere com o cartel, recusa homônimo, grava no
## arquivo do aparelho e refina um atleta regional da carreira (lutas de verdade, cartel e
## repertório), que volta igual pelo save. Sem rede: as páginas de verdade se conferem no aparelho.
## godot --headless --path . --script res://tools/historico_web_test.gd

var fails := 0


func _ok(cond: bool, what: String) -> void:
	print(("ok   " if cond else "FALHA ") + what)
	if not cond:
		fails += 1


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FightHistoryWeb.STORE))
	var espn := FightHistoryWeb.espn(_read("res://tests/web/espn_historia.html"))
	var lutas: Array = espn.get("lutas", [])
	_ok(lutas.size() == 5, "ESPN: 5 lutas (%d)" % lutas.size())
	if lutas.size() == 5:
		_ok(lutas[0][1] == "V" and lutas[0][3] == "KO" and String(lutas[0][4]) == "nocaute (chute alto)" and int(lutas[0][5]) == 1 and lutas[0][6] == "2:15", "ESPN: nocaute com chute alto no 1º round")
		_ok(lutas[0][8] == 1, "ESPN: luta de cinturão marcada")
		_ok(lutas[1][3] == "FIN" and String(lutas[1][4]) == "finalização (mata-leão)", "ESPN: mata-leão")
		_ok(lutas[2][1] == "D" and String(lutas[2][4]) == "decisão dividida", "ESPN: derrota por decisão dividida")
		_ok(lutas[3][3] == "TKO" and String(lutas[3][4]).contains("cotoveladas"), "ESPN: TKO com cotoveladas")
		_ok(lutas[4][1] == "SR", "ESPN: sem resultado")
	_ok(int(espn.get("altura", 0)) == 178 and int(espn.get("envergadura", 0)) == 183 and String(espn.get("nasc", "")) == "1994-05-21", "ESPN: medidas e nascimento")
	_ok(String(espn.get("equipe", "")) == "Ankos MMA Poznan" and String(espn.get("apelido", "")) == "Hammer", "ESPN: equipe e apelido")
	var sher := FightHistoryWeb.sherdog(_read("res://tests/web/sherdog_lutador.html"))
	var sl: Array = sher.get("lutas", [])
	_ok(sl.size() == 3, "Sherdog: 3 lutas profissionais, sem a amadora (%d)" % sl.size())
	if sl.size() == 3:
		_ok(sl[0][0] == "2025-11-15" and sl[0][2] == "Piotr Exemplo" and String(sl[0][7]).begins_with("KSW 112"), "Sherdog: data, adversário e evento")
		_ok(sl[2][3] == "FIN" and int(sl[2][5]) == 2 and sl[2][6] == "3:40", "Sherdog: finalização no 2º round")
	var wiki := FightHistoryWeb.wiki(_read("res://tests/web/wiki_tabela.txt"))
	var wl: Array = wiki.get("lutas", [])
	_ok(wl.size() == 3, "Wikipedia: 3 lutas (%d)" % wl.size())
	if wl.size() == 3:
		_ok(wl[0][0] == "2025-11-15" and wl[0][3] == "KO" and wl[0][8] == 1, "Wikipedia: data, nocaute e cinturão")
		_ok(wl[1][0] == "2025-06-07" and wl[1][3] == "FIN", "Wikipedia: data em números e finalização")
		_ok(wl[2][1] == "D", "Wikipedia: derrota")
	# Conferência com o cartel.
	var good := FightHistoryWeb.build_item(espn, [3, 1, 0], "POL", false)
	_ok(String(good.get("motivo", "x")) == "" and (good.lutas as Array)[0][0] == "2023-09-09", "lista em ordem e aceita com o cartel 3-1")
	_ok(good.get("rep") is Dictionary and int(good.rep.get("n", 0)) == 5, "repertório montado")
	var wrong := FightHistoryWeb.build_item(espn, [0, 0, 0], "POL", false)
	_ok(String(wrong.get("motivo", "")) != "", "homônimo com cartel bem maior é recusado")
	var abroad := FightHistoryWeb.build_item(espn, [30, 10, 0], "BRA", false)
	_ok(String(abroad.get("motivo", "")).contains("país"), "lista parcial de outro país é recusada")
	# Na carreira: um regional sem histórico ganha as lutas.
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 12, "Las Vegas", "", true)
	var target: Fighter = null
	for f: Fighter in w.fighters.values():
		if RealWorld.is_real_fighter(f) and f.vida.has("liga_real") and not RealBouts.has(f) and f.history.is_empty() and int(f.record.w) >= 4:
			target = f
			break
	_ok(target != null, "achou um regional sem histórico")
	if target != null:
		var local := espn.duplicate(true)
		local.erase("pais_espn")
		var item := FightHistoryWeb.build_item(local, [int(target.record.w), int(target.record.l), 0], target.nation, false)
		_ok(String(item.get("motivo", "x")) == "", "a amostra bate com o cartel do regional")
		_ok(FightHistoryWeb.save_item(FightHistoryWeb.key_of(target), item) == OK, "grava no arquivo do aparelho")
		FightHistoryWeb.refine(target, item)
		_ok(RealBouts.has(target) and RealBouts.raw(target).size() == 5, "o atleta passa a ter as 5 lutas de verdade")
		_ok(target.vida.has("rep"), "repertório aplicado")
		var past := PastFights.of(w, target)
		_ok(past.size() >= 4, "a ficha monta as lutas antigas (%d)" % past.size())
		var back := GameWorld.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
		_ok(RealBouts.raw(back.fighter(target.id)).size() == 5, "volta igual pelo save")
		# O arquivo é relido do disco (outra sessão do jogo).
		FightHistoryWeb._store_loaded = false
		_ok(FightHistoryWeb.count() == 1 and not FightHistoryWeb.item(FightHistoryWeb.key_of(target)).has("motivo"), "arquivo relido do disco, limpo")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FightHistoryWeb.STORE))
	print("falhas: %d" % fails)
	quit(1 if fails > 0 else 0)
