extends SceneTree
## godot --headless --path . --script res://tools/style_scout_probe.gd
## Estatísticas agregadas, médias públicas e prévia sem efeitos na carreira.
const Scout := preload("res://scripts/generation/style_scout.gd")
const FULL := {"n":12, "s":9000, "sig":500, "sig_att":1000, "opp_sig":420, "opp_sig_att":900,
	"leg":69, "leg_att":85, "kd":3, "opp_kd":2, "ctrl":3980, "td":42, "td_att":77,
	"opp_td":4, "opp_td_att":26, "sub":3}
var failures := 0


func _check(value: bool, why: String) -> void:
	if not value:
		if failures < 8:
			printerr(why)
		failures += 1


func _missing() -> void:
	var empty := Scout.analyze({})
	_check(not empty.ok and not empty.can_apply and empty.confidence == 0 and empty.attrs.is_empty(), "Perfil vazio")
	var unavailable := Scout.analyze({"n":6, "metrics":{"slpm":0, "sapm":0, "td_avg":0, "str_def":0}})
	_check(not unavailable.ok and not unavailable.can_apply, "Perfil sem estatísticas")
	for d: Dictionary in [{"n":1, "s":28, "td":1, "sig":8}, {"n":2, "s":1200, "td":6, "td_att":7},
		{"n":6, "s":720, "kd":4, "sig":90}, {"n":5, "s":900, "ctrl":720},
		{"metrics":{"slpm":6.0, "sapm":5.0, "td_avg":2.2}}]:
		var r := Scout.analyze(d)
		_check(r.ok and not r.can_apply and not r.specialist and r.attrs.is_empty(), "Pouca evidência alterou a ficha")
	var invalid := Scout.analyze({"n":11, "s":0, "ctrl":10, "td":23, "td_att":0, "sig":50,
		"sig_att":10, "opp_td":0, "opp_td_att":0, "metrics":{"str_def":NAN, "sapm":INF, "td_def":1.0}})
	_check(not invalid.can_apply and not invalid.metrics.has("td_def") and not invalid.metrics.has("str_acc"), "Divisor ou total inconsistente")
	var partial := Scout.analyze({"n":10, "s":9000, "td":0, "td_att":0, "sig":450, "sig_att":870, "opp_sig":310})
	_check(not partial.metrics.has("td_acc") and not partial.attrs.has("queda"), "Sem tentativas virou precisão baixa")
	_check(not partial.metrics.has("ctrl_share") and not partial.attrs.has("por_cima"), "Controle ausente virou zero")
	_check(not partial.metrics.has("leg_share") and partial.scores.boxe == 0, "Sem alvos virou boxe")


func _profiles() -> void:
	var sample := FULL.duplicate(true)
	var report := Scout.analyze(sample)
	_check(report.can_apply and report.specialist and report.base == "wrestling", "Especialista em quedas")
	_check(is_equal_approx(report.metrics.td_avg, 4.2) and is_equal_approx(report.metrics.td_def, 22.0/26.0), "Unidades de queda")
	_check(is_equal_approx(report.metrics.slpm, 500.0/150.0), "Golpes por minuto")
	_check(sample == FULL and report == Scout.analyze(sample), "Leitura alterou a fonte ou sorteou o resultado")
	var website := Scout.analyze({"n":12, "metrics":{"slpm":3.33, "sapm":2.8, "str_acc":0.5,
		"str_def":0.533, "td_avg":4.2, "td_acc":0.545, "td_def":0.846, "sub_avg":0.3}})
	_check(website.can_apply and website.base == "wrestling" and website.seconds == 0, "Médias sem totais")
	_check(website.confidence < report.confidence and not website.attrs.has("chutes"), "Perfil sem duração equivaleu a totais")
	var compact := {"n":12, "s":9000, "td":4, "td_att":10, "ctrl":800, "sig":890, "sig_att":1700, "leg":38, "leg_att":49}
	var boxing := Scout.analyze(FULL.merged(compact, true))
	_check(boxing.base == "boxe" and boxing.specialist, "Volume sem chutes")
	var kicks := Scout.analyze(FULL.merged(compact, true).merged({"leg":315, "leg_att":390}, true), {"estilo":"muay_thai"})
	_check(kicks.base == "muay_thai" and kicks.scores.kickboxing > 80 and kicks.attrs.chutes > 70, "Arte compatível deveria ser preservada")
	var ground := Scout.analyze(FULL.merged({"sub":25, "td":9, "td_att":16}, true), {"base":"bjj"})
	_check(ground.specialist and ground.base == "bjj" and ground.attrs.finalizacao > 70, "Busca de finalizações")
	var open := Scout.analyze(FULL.merged({"sig":982, "sig_att":1740, "opp_sig":945, "opp_sig_att":1460}, true))
	_check(open.chaos >= 64 and not open.specialist and open.label == "Trocação aberta", "Pressão nos dois sentidos")
	_check(boxing.chaos < 45, "Volume sozinho virou trocação aberta")
	var recent := []
	for i in 4:
		recent.append(["2023-01-01", "V", "Rival", "DEC", 3, "5:00", "Evento", 91, 84, 1, 0])
	recent.append(["2024-05-01", "V", "Rival", "KO/TKO", 1, "0:12", "Evento", 5, 3, 0, 0])
	var rows := Scout.analyze(FULL.merged({"recent":recent}))
	_check(rows.metrics.open_share == 1.0 and rows.metrics.recent_n == 4, "Recorte recente e desfecho rápido")
	var history := recent.map(func(t: Array): return {"round":t[4], "time":t[5], "sig":t[7], "opp_sig":t[8]})
	_check(rows == Scout.analyze(FULL.merged({"history":history})), "Histórico do site e catálogo divergiram")
	_check(not Scout.analyze(FULL.merged({"recent":[["2023-01-01", "V", "Rival", "DEC", 3, "5:00"]]})).metrics.has("recent_n"), "Histórico antigo ganhou métricas inventadas")


func _editor() -> void:
	var f := Fighter.new()
	for k: String in Fighter.ATTRS:
		f.attrs[k] = 82.0
	f.base = "boxe"
	f.look = {"ink":{"delt_l":{"m":"waves"}}}
	f.record.w = 17
	f.attrs.qi = 73.987654
	f.progress.maos = 0.123456
	var before := f.to_dict().duplicate(true)
	var report := Scout.analyze(FULL, {"base":f.base, "attrs":f.attrs, "atributos":{"queda":70.0}})
	var copy := Scout.preview(f, report)
	_check(copy.attrs.qi == f.attrs.qi and copy.progress == f.progress, "Prévia perdeu precisão")
	_check(copy.base == "wrestling" and copy.base2 == "boxe" and copy.a("queda") > 82, "Prévia da escola e das notas")
	copy.record.w += 1
	copy.look.ink.delt_l.m = "outro"
	_check(before == f.to_dict(), "Prévia alterou o original")
	Scout.apply_to(f, Scout.analyze({"n":1, "s":120, "sig":9}))
	_check(before == f.to_dict(), "Aplicou amostra insuficiente")
	var expected := before.duplicate(true)
	Scout.apply_to(f, report)
	var after := f.to_dict().duplicate(true)
	for key: String in ["base", "base2", "attrs"]:
		expected[key] = after[key]
	_check(expected == after and copy.attrs == f.attrs, "Alterou campos de outra área")
	Scout.apply_to(f, report)
	_check(after == f.to_dict(), "Acumulou o mesmo ajuste duas vezes")


func _catalog(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var athletes: Dictionary = data.get("athletes", data)
	var read := 0
	var allowed := 0
	var profiles := {}
	for id: String in athletes:
		var row: Dictionary = athletes[id]
		var r := Scout.analyze(row)
		read += int(r.ok)
		allowed += int(r.can_apply)
		profiles[r.label] = int(profiles.get(r.label, 0)) + 1
		_check(Styles.bases().has(r.base) and r.base != r.base2 and (r.base2 == "" or Styles.bases().has(r.base2)), "Arte inválida")
		_check(r.reasons.size() <= 4 and r.warnings.size() <= 2 and r.confidence >= 0 and r.confidence <= 100, "Resumo inválido")
		_check(not r.can_apply or (r.n >= 3 and r.seconds >= 900 and not r.reasons.is_empty()), "Aplicação sem cobertura")
		for v: float in r.metrics.values():
			_check(is_finite(v), "Indicador não finito")
		for k: String in r.attrs:
			_check(k in Scout.SKILLS and absi(r.attrs[k] - 70) <= 9, "Atributo fora dos limites")
	_check(read > 0 and allowed > 0 and allowed < athletes.size(), "Catálogo vazio ou sem filtro")
	print(path, " · ", athletes.size(), " registros · ", read, " leituras · ", allowed, " aplicáveis · ", profiles)


func _initialize() -> void:
	_missing()
	_profiles()
	_editor()
	_catalog("res://data/world/ufc_sample.json")
	_catalog("res://data/world/scout.json")
	print("Sonda de estilo · falhas ", failures)
	quit(int(failures > 0))
