class_name UfcSample
extends RefCounted
## Amostra fechada em 12/12/2026. Só entra na geração do Mundo real e na ficha.
## Não insere lutas no histórico da liga nem altera o placar de uma carreira em curso.

static var _data: Dictionary = {}


static func of(f: Fighter) -> Dictionary:
	var id := String(f.vida.get("ufcstats", ""))
	if id.is_empty():
		return {}
	if _data.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DataDB.WorldMod.path_for("res://data/world/ufc_sample.json")))
		if raw is Dictionary:
			_data = raw
	return _data.get(id, {})


## Diferença para uma referência de jogo. Um punhado de tentativas não vale
## uma carreira inteira. Sem exposição, o ajuste é exatamente zero.
static func _rate(hits: float, tries: float, ref: float, prior: float) -> float:
	return (hits - ref * tries) / (tries + prior)


## Aproximações de repertório do jogo. Controle isolado, uma única
## finalização ou golpes no corpo não identificam uma escola de formação.
## O denominador acrescenta tempo de exposição para moderar amostras curtas.
static func complement(primary: String, sample: Dictionary) -> String:
	if int(sample.get("n", 0)) < 3 or float(sample.get("s", 0.0)) < 900.0:
		return ""
	var units := float(sample.s) / 900.0
	var attempts := float(sample.sig_att)
	var leg_share := (float(sample.leg_att) + 15.0) / (attempts + 140.0)
	var pressure := (attempts + 210.0) / (units + 2.0)
	var control := (float(sample.ctrl) + 270.0) / (float(sample.s) + 1800.0)
	var takedowns := (float(sample.td) + 2.5) / (units + 2.0)
	var submissions := (float(sample.sub) + 1.0) / (units + 2.0)
	var scores := {}
	if primary not in ["wrestling", "folkstyle", "greco"] and float(sample.td_att) >= 5:
		scores["wrestling"] = takedowns / 1.9 + (control - 0.20) * 0.8
	if primary not in ["bjj", "nogi", "luta_livre"] and float(sample.sub) >= 3:
		scores["nogi"] = submissions / 0.83
	if primary not in ["kickboxing", "muay_thai", "dutch_kb"] and float(sample.leg_att) >= 18:
		scores["kickboxing"] = leg_share / 0.15
	if primary != "boxe" and leg_share < 0.11 and attempts >= 180.0:
		scores["boxe"] = pressure / 118.0
	var best := 1.0
	var second := ""
	for school: String in scores:
		if float(scores[school]) > best:
			best = float(scores[school])
			second = school
	return second


static func _add(f: Fighter, key: String, delta: float) -> void:
	f.attrs[key] = clampf(f.a(key) + clampf(delta, -5.0, 5.0), 15.0, 98.0)


static func calibrate(f: Fighter, d: Dictionary) -> void:
	if d.is_empty():
		return
	var units := float(d.s) / 900.0
	var pressure := _rate(float(d.sig_att), units, 117.0, 4.0)
	var precision := _rate(float(d.sig), float(d.sig_att), 0.45, 350.0)
	var diff := _rate(float(d.sig) - float(d.opp_sig), units, 0.0, 5.0)
	_add(f, "maos", 26.0 * precision + diff * 0.07)
	_add(f, "defesa", -38.0 * _rate(float(d.opp_sig), float(d.opp_sig_att), 0.45, 300.0))
	_add(f, "chutes", 0.27 * _rate(float(d.leg), units, 7.0, 4.0))
	_add(f, "potencia", 5.5 * _rate(float(d.kd), units, 0.42, 6.0))
	_add(f, "cardio", pressure * 0.06 + float(d.n) / (float(d.n) + 12.0))
	_add(f, "queda", 16.0 * _rate(float(d.td), float(d.td_att), 0.38, 18.0)
		+ 0.85 * _rate(float(d.td), units, 1.5, 4.0))
	_add(f, "def_queda", -24.0 * _rate(float(d.opp_td), float(d.opp_td_att), 0.34, 20.0))
	var control := _rate(float(d.ctrl), float(d.s), 0.18, 3600.0)
	_add(f, "por_cima", control * 18.0)
	_add(f, "clinch", control * 10.0)
	_add(f, "finalizacao", _rate(float(d.sub), units, 0.65, 5.0) * 3.2)
	_add(f, "qi", diff * 0.08 + (float(d.n) - 8.0) * 0.14)


## Mantém os métodos observados até o limite do cartel da ficha. A parte
## sem registro segue as aptidões e a distribuição da amostra (prior de 6).
static func methods(f: Fighter, side: String, total: int, d: Dictionary) -> Array[int]:
	var win := side == "_w"
	var ko := mini(total, int(d.get("ko" + side, 0)))
	var sub := mini(total - ko, int(d.get("sub" + side, 0)))
	var dec := mini(total - ko - sub, int(d.get("dec" + side, 0)))
	var missing := total - ko - sub - dec
	var power := f.a("potencia") - f.a("finalizacao") if win else f.a("def_finalizacao") - f.a("queixo")
	var strikes := clampf(0.33 + power * 0.007, 0.09, 0.57)
	var grappling := clampf(0.22 - power * 0.007, 0.06, 0.46)
	var divisor := float(ko + sub + dec + 6)
	ko += roundi(missing * (ko + strikes * 6.0) / divisor)
	sub += roundi(missing * (sub + grappling * 6.0) / divisor)
	return [ko, mini(total - ko, sub)]


static func streak(d: Dictionary) -> int:
	var form := String(d.get("form", ""))
	var run := 0
	for i in range(form.length() - 1, -1, -1):
		if form[i] != form[-1] or form[i] not in ["V", "D"]:
			break
		run += 1 if form[i] == "V" else -1
	return run
