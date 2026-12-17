class_name FighterInfo
extends RefCounted
## Dados do lutador achados na internet (3.27, ficha da ESPN via RealPhotoRequest.info): o que
## muda na ficha do jogo e o que fica só para consulta. Muda apenas a biografia (apelido,
## altura, envergadura, nascimento e base). Cartel, equipe e categoria são do mundo do jogo e
## aparecem só para comparar.

const MONTHS := ["jan", "fev", "mar", "abr", "mai", "jun", "jul", "ago", "set", "out", "nov", "dez"]


## {campo: valor novo} só do que a ficha da internet diz e o jogo tem diferente.
static func changes(f: Fighter, data: Dictionary, _w: GameWorld = null) -> Dictionary:
	var out := {}
	if f == null or data.is_empty():
		return out
	var nick := String(data.get("apelido", "")).strip_edges()
	if nick != "" and nick != f.nickname:
		out["nickname"] = nick
	var h := int(data.get("altura", 0))
	if h >= 140 and h <= 225 and h != f.height_cm:
		out["height_cm"] = h
	var r := int(data.get("envergadura", 0))
	if r >= 140 and r <= 235 and r != f.reach_cm:
		out["reach_cm"] = r
	var born: Variant = data.get("nascimento")
	if born is Array and (born as Array).size() >= 2:
		var y := int(born[0])
		var m := int(born[1])
		if y >= 1955 and y <= 2010 and m >= 1 and m <= 12 and (y != f.birth_year or m != f.birth_month):
			out["birth_year"] = y
			out["birth_month"] = m
	var stance := String(data.get("base", ""))
	if stance == "canhoto" and not f.southpaw:
		out["southpaw"] = true
	elif stance == "destro" and f.southpaw:
		out["southpaw"] = false
	return out


static func apply(f: Fighter, change: Dictionary) -> void:
	for k: String in change:
		f.set(k, change[k])
	if not change.is_empty():
		f.vida["ficha_web"] = int(Time.get_unix_time_from_system())


static func _born_text(y: int, m: int) -> String:
	return "%s/%d" % [MONTHS[clampi(m - 1, 0, 11)], y]


## Linhas para a tela: [rótulo, valor da internet (com o do jogo quando muda), muda?].
static func rows(f: Fighter, data: Dictionary, w: GameWorld = null) -> Array:
	var change := changes(f, data, w)
	var out: Array = []
	var pair := func(label: String, web: String, game: String, changed: bool) -> void:
		if web == "":
			return
		out.append([I18n.t(label), (web + "   (" + I18n.t("no jogo: ") + game + ")") if changed and game != "" else web, changed])
	pair.call("Apelido", String(data.get("apelido", "")), f.nickname if f.nickname != "" else "—", change.has("nickname"))
	if data.has("altura"):
		pair.call("Altura", "%d cm" % int(data.altura), "%d cm" % f.height_cm, change.has("height_cm"))
	if data.has("envergadura"):
		pair.call("Envergadura", "%d cm" % int(data.envergadura), "%d cm" % f.reach_cm, change.has("reach_cm"))
	var born: Variant = data.get("nascimento")
	if born is Array and (born as Array).size() >= 2:
		pair.call("Nascimento", _born_text(int(born[0]), int(born[1])), _born_text(f.birth_year, f.birth_month), change.has("birth_year"))
	var stance := String(data.get("base", ""))
	if stance != "":
		var names := {"canhoto": "Canhoto", "destro": "Destro", "troca": "Troca de base"}
		pair.call("Base", I18n.t(names.get(stance, stance)), I18n.t("Canhoto") if f.southpaw else I18n.t("Destro"), change.has("southpaw"))
	var rec: Variant = data.get("cartel")
	if rec is Array and (rec as Array).size() == 3:
		var game := "%d-%d-%d" % [int(f.record.get("w", 0)), int(f.record.get("l", 0)), int(f.record.get("d", 0))]
		pair.call("Cartel", "%d-%d-%d" % [int(rec[0]), int(rec[1]), int(rec[2])], game, false)
	pair.call("Equipe", String(data.get("equipe", "")), "", false)
	pair.call("País", String(data.get("pais", "")), "", false)
	pair.call("Categoria", String(data.get("categoria", "")), "", false)
	return out
