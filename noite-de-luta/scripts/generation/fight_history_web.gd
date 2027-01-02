class_name FightHistoryWeb
extends RefCounted
## Carreira luta a luta pela internet (3.48), no aparelho: o botão "Buscar na internet" do Editor
## do Mundo Real e da ficha. Lê três fontes, nesta ordem:
## 1. ESPN: a página de histórico (`window['__espnfitt__']`, o mesmo que `tools/lutas_ligas.py` lê);
## 2. Sherdog: a tabela "Fight History - Pro" da página do lutador;
## 3. Wikipedia: a tabela {{MMA record}} do verbete (só os mais conhecidos têm).
## Cada luta sai no formato de `lutas_ligas.json` ([data, V/D/E/SR, adversário, método, detalhe,
## round, m:ss, evento, cinturão, ""]), mais repertório, pontos fortes e traço que o cartel mostra
## (como o `profile_of` da ferramenta). O que chega fica em `user://lutas_internet.json` (nunca no
## save nem no APK), e `RealBouts` lê esse arquivo junto com o do jogo.
##
## As três leituras são de texto: daqui não dá para conferir contra as páginas de verdade, então os
## testes (`tools/historico_web_test.gd`) usam amostras no formato que cada site publica.

const STORE := "user://lutas_internet.json"
const ESPN_HISTORY := "https://www.espn.com/mma/fighter/history/_/id/"

const ARMA := {"soco": "socos", "soco_corpo": "socos no corpo", "chute_alto": "chute alto", "chute_corpo": "chute no corpo",
	"chute_baixo": "chutes nas pernas", "joelhada": "joelhada", "joelhada_voadora": "joelhada voadora",
	"cotovelada": "cotoveladas", "chute_giratorio": "chute giratório", "backfist": "backfist giratório"}
const SUB_PT := {"mata_leao": "mata-leão", "guilhotina": "guilhotina", "katagatame": "katagatame", "triangulo": "triângulo",
	"chave_braco": "chave de braço", "darce": "d'arce", "anaconda": "anaconda", "kimura": "kimura",
	"chave_calcanhar": "chave de calcanhar", "chave_joelho": "chave de joelho", "botinha": "botinha",
	"neck_crank": "chave de pescoço", "ezekiel": "ezequiel", "twister": "twister", "americana": "americana",
	"omoplata": "omoplata", "norte_sul": "estrangulamento norte-sul"}
const SUBS := [["Rear Naked", "mata_leao"], ["Rear-Naked", "mata_leao"], ["Guillotine", "guilhotina"], ["Arm Triangle", "katagatame"],
	["Arm-Triangle", "katagatame"], ["Triangle", "triangulo"], ["Armbar", "chave_braco"], ["Arm Bar", "chave_braco"], ["D'Arce", "darce"],
	["Anaconda", "anaconda"], ["Kimura", "kimura"], ["Heel Hook", "chave_calcanhar"], ["Kneebar", "chave_joelho"], ["Ankle", "botinha"],
	["Neck Crank", "neck_crank"], ["Ezekiel", "ezekiel"], ["Twister", "twister"], ["Americana", "americana"],
	["Omoplata", "omoplata"], ["North-South", "norte_sul"], ["Peruvian", "darce"], ["Von Flue", "katagatame"]]
const STRIKE_ARMS := ["chute_alto", "chute_corpo", "chute_baixo", "joelhada", "cotovelada", "chute_giratorio", "backfist", "joelhada_voadora"]
const FLASHY := ["chute_giratorio", "backfist", "joelhada_voadora"]
const GUARD_SUBS := ["triangulo", "chave_braco", "omoplata"]
const MONTHS := {"jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6, "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12}
const COUNTRY_ALIAS := {"BRN": "BHR", "DRC": "COD", "NGR": "NGA", "IRI": "IRN", "LAT": "LVA", "SKO": "KOR", "PHL": "PHI"}

static var _store: Dictionary = {}
static var _store_loaded := false
## Sobe a cada gravação (as telas e o RealBouts recarregam).
static var revision := 0


# --- Arquivo do aparelho ---------------------------------------------------------------------

static func store() -> Dictionary:
	if not _store_loaded:
		_store_loaded = true
		_store = {}
		if FileAccess.file_exists(STORE):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(STORE))
			if d is Dictionary and int(d.get("version", 0)) == 1 and d.get("atletas") is Dictionary:
				_store = d.atletas
	return _store


static func item(key: String) -> Dictionary:
	var v: Variant = store().get(key, {})
	return v if v is Dictionary else {}


static func save_item(key: String, it: Dictionary) -> Error:
	put(key, it)
	return flush()


## Guarda na memória (o lote grava de tempos em tempos com `flush`).
static func put(key: String, it: Dictionary) -> void:
	if (it.get("lutas", []) as Array).is_empty():
		return
	var clean := it.duplicate(true)
	clean.erase("motivo")
	clean.erase("extra")
	var all := store()
	all[key] = clean
	_store = all
	RealBouts.reload_user()


static func flush() -> Error:
	var all := store()
	var tmp := STORE + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var payload := JSON.stringify({"version": 1, "atletas": all})
	file.store_string(payload)
	file.close()
	if FileAccess.get_file_as_string(tmp) != payload:
		return ERR_FILE_CANT_WRITE
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(STORE))
	if err == OK:
		revision += 1
	return err


static func count() -> int:
	return store().size()


# --- Textos comuns ---------------------------------------------------------------------------

static func _fold(s: String) -> String:
	return RealPhotos.slug(s, "").replace("-", " ")


## Arma e lugar de um nocaute pelo texto ("Punches", "Head Kick", "Elbows on the ground").
static func weapon(detail: String) -> Array:
	var d := detail.to_lower()
	if "spinning back fist" in d or "backfist" in d:
		return ["backfist", "dist"]
	if "wheel" in d or ("spinning" in d and "kick" in d):
		return ["chute_giratorio", "dist"]
	if "flying knee" in d:
		return ["joelhada_voadora", "dist"]
	var where := "dist"
	for w: String in ["ground", "mount", "guard", "back control", "side control", "crucifix", "slam"]:
		if w in d:
			where = "chao"
	if where == "dist" and "clinch" in d:
		where = "clinch"
	if "elbow" in d:
		return ["cotovelada", where]
	if "knee" in d:
		return ["joelhada", where]
	if "kick" in d:
		if "head" in d or "high" in d:
			return ["chute_alto", where]
		if "body" in d:
			return ["chute_corpo", where]
		if "leg" in d or "low" in d:
			return ["chute_baixo", where]
	if "punch" in d:
		return ["soco_corpo" if "body" in d else "soco", where]
	return ["", where]


static func sub_of(detail: String) -> String:
	var low := detail.to_lower()
	for it: Array in SUBS:
		if String(it[0]).to_lower() in low:
			return String(it[1])
	return ""


## Resultado, método e detalhe a partir do resultado ("W", "L", "D", "NC") e do texto do método
## ("KO/TKO (Punches)", "Submission (Rear-Naked Choke)", "Decision - Unanimous"). Devolve
## [res, método, detalhe, arma, lugar, finalização].
static func method_of(rs: String, dcsn: String) -> Array:
	var d := dcsn.strip_edges()
	var low := d.to_lower()
	var inner := ""
	if "(" in d and ")" in d:
		inner = d.substr(d.find("(") + 1, d.rfind(")") - d.find("(") - 1)
	elif " - " in d:
		inner = d.get_slice(" - ", 1)
	var res: String = {"W": "V", "L": "D", "D": "E"}.get(rs.to_upper(), "SR")
	if "no contest" in low or "overturned" in low or res == "SR" or (res == "E" and d == ""):
		return ["SR", "SR", "sem resultado", "", "", ""]
	if res == "E":
		return ["E", "EMP", "empate" + (" dividido" if "split" in low else (" majoritário" if "majority" in low else "")), "", "", ""]
	if "decision" in low or low.begins_with("dec"):
		var kind := "dividida" if "split" in low else ("majoritária" if "majority" in low else "unânime")
		return [res, "DEC", "decisão " + kind, "", "", ""]
	if "submission" in low or low.begins_with("sub"):
		var key := sub_of(inner if inner != "" else d)
		return [res, "FIN", ("finalização (%s)" % SUB_PT[key]) if SUB_PT.has(key) else "finalização", "", "", key]
	if "doctor" in low:
		return [res, "TKO", "interrupção médica", "", "", ""]
	if "retirement" in low or "corner" in low:
		return [res, "TKO", "desistência no córner", "", "", ""]
	if "injury" in low:
		return [res, "TKO", "lesão", "", "", ""]
	if "ko" in low:
		var aw := weapon(inner)
		var kind := "TKO" if low.begins_with("tko") or aw[1] == "chao" else "KO"
		if String(aw[0]) != "":
			return [res, kind, "nocaute (%s)" % (String(ARMA.get(aw[0], "socos")) + (" no chão" if aw[1] == "chao" else "")), aw[0], aw[1], ""]
		if aw[1] == "chao":
			return [res, "TKO", "nocaute (socos no chão)", "", "chao", ""]
		return [res, kind, "nocaute técnico" if kind == "TKO" else "nocaute", "", aw[1], ""]
	if low.begins_with("dq") or "disqualif" in low:
		return [res, "DEC", "desclassificação", "", "", ""]
	return [res, "DEC", "", "", "", ""]


static func _clock(t: String) -> String:
	var m := RegEx.create_from_string("^\\s*(\\d{1,2}):(\\d\\d)\\s*$").search(t)
	return "%d:%s" % [int(m.get_string(1)), m.get_string(2)] if m != null else "5:00"


static func _round(t: String) -> int:
	var m := RegEx.create_from_string("(\\d)").search(t)
	return clampi(int(m.get_string(1)), 1, 5) if m != null else 1


## "May 9, 2026", "9 May 2026", "May / 09 / 2026", "2026-05-09" → "2026-05-09" ("" se não der).
static func date_of(text: String) -> String:
	var t := text.strip_edges()
	var iso := RegEx.create_from_string("(\\d{4})-(\\d\\d)-(\\d\\d)").search(t)
	if iso != null:
		return "%s-%s-%s" % [iso.get_string(1), iso.get_string(2), iso.get_string(3)]
	var words := RegEx.create_from_string("([A-Za-z]{3,9})\\.?\\s*/?\\s*(\\d{1,2})\\s*[,/]?\\s*/?\\s*(\\d{4})").search(t)
	if words != null and MONTHS.has(words.get_string(1).left(3).to_lower()):
		return "%s-%02d-%02d" % [words.get_string(3), int(MONTHS[words.get_string(1).left(3).to_lower()]), int(words.get_string(2))]
	var dmy := RegEx.create_from_string("(\\d{1,2})\\s+([A-Za-z]{3,9})\\.?\\s+(\\d{4})").search(t)
	if dmy != null and MONTHS.has(dmy.get_string(2).left(3).to_lower()):
		return "%s-%02d-%02d" % [dmy.get_string(3), int(MONTHS[dmy.get_string(2).left(3).to_lower()]), int(dmy.get_string(1))]
	return ""


## Uma luta no formato do jogo, com o que o perfil usa à parte ([arma, lugar, finalização]).
static func _fight(day: String, rs: String, opp: String, dcsn: String, rnd: String, tm: String, event: String, title: bool) -> Array:
	var m := method_of(rs, dcsn)
	return [[day, m[0], opp.strip_edges(), m[1], m[2], _round(rnd), _clock(tm), event.strip_edges(), 1 if title else 0, ""],
		[m[3], m[4], m[5]]]


# --- ESPN --------------------------------------------------------------------------------------

## A página de histórico da ESPN: {lutas, extra, altura, envergadura, equipe, apelido, nasc, pais_espn}.
static func espn(html: String) -> Dictionary:
	var m := RegEx.create_from_string("(?s)window\\['__espnfitt__'\\]\\s*=\\s*(\\{.*?\\});\\s*</script>").search(html)
	if m == null:
		return {}
	var d: Variant = JSON.parse_string(m.get_string(1))
	if not d is Dictionary:
		return {}
	var p: Variant = (((d as Dictionary).get("page", {}) as Dictionary).get("content", {}) as Dictionary).get("player", {})
	if not p is Dictionary:
		return {}
	var hdr: Dictionary = ((p as Dictionary).get("plyrHdr", {}) as Dictionary).get("ath", {})
	var fights: Array = []
	var extra: Array = []
	var hist: Variant = (p as Dictionary).get("fghtHstr", [])
	for f: Variant in (hist if hist is Array else []):
		if not f is Dictionary:
			continue
		var day := str(f.get("hdate", "")).left(10)
		if not RegEx.create_from_string("^\\d{4}-\\d\\d-\\d\\d$").search(day):
			continue
		var it := _fight(day, str(f.get("rslt", "")), str(f.get("opp", "")), str(f.get("dcsn", "") if f.get("dcsn") != null else ""),
			str(f.get("rnd", "1")), str(f.get("htime", "5:00") if f.get("htime") != null else "5:00"), str(f.get("evnt", "")), bool(f.get("ttlFght", false)))
		fights.append(it[0])
		extra.append(it[1])
	var out := {"lutas": fights, "extra": extra, "fonte": "espn", "espn": str((p as Dictionary).get("playerId", ""))}
	var dob := RegEx.create_from_string("(\\d{1,2})/(\\d{1,2})/(\\d{4})").search(str(hdr.get("dobRaw", "")))
	if dob != null:
		out["nasc"] = "%s-%02d-%02d" % [dob.get_string(3), int(dob.get_string(1)), int(dob.get_string(2))]
	var ht := RegEx.create_from_string("(\\d+)'\\s*(\\d+)").search(str(hdr.get("htOnly", "")))
	if ht != null:
		var h := roundi((int(ht.get_string(1)) * 12 + int(ht.get_string(2))) * 2.54)
		if h >= 145 and h <= 215:
			out["altura"] = h
	var rc := RegEx.create_from_string("([\\d.]+)").search(str(hdr.get("rch", "")))
	if rc != null:
		var r := roundi(float(rc.get_string(1)) * 2.54)
		if r >= 150 and r <= 220 and (not out.has("altura") or absi(r - int(out.altura)) <= 25):
			out["envergadura"] = r
	for k: Array in [["tm", "equipe"], ["ncknm", "apelido"], ["cntryShrt", "pais_espn"]]:
		if str(hdr.get(k[0], "") if hdr.get(k[0]) != null else "").strip_edges() != "":
			out[k[1]] = str(hdr[k[0]]).strip_edges()
	return out


# --- Sherdog -----------------------------------------------------------------------------------

## A tabela "Fight History - Pro" da página do lutador no Sherdog: {lutas, extra}.
static func sherdog(html: String) -> Dictionary:
	var start := html.find("fight_history")
	if start < 0:
		return {}
	var body := html.substr(start)
	# Só a parte profissional: a amadora e as exibições vêm em outro módulo depois.
	for stop: String in ["Amateur", "Exhibition", "Upcoming"]:
		var cut := body.find("Fight History - " + stop)
		if cut > 0:
			body = body.left(cut)
	var fights: Array = []
	var extra: Array = []
	var rows := RegEx.create_from_string("(?is)<tr[^>]*>(.*?)</tr>").search_all(body)
	var cell := RegEx.create_from_string("(?is)<td[^>]*>(.*?)</td>")
	var tag := RegEx.create_from_string("(?s)<[^>]+>")
	for row: RegExMatch in rows:
		var cells := cell.search_all(row.get_string(1))
		if cells.size() < 6:
			continue
		var raw: Array = cells.map(func(c: RegExMatch) -> String: return c.get_string(1))
		var res_m := RegEx.create_from_string("final_result\\s+(win|loss|draw|nc|no-contest)").search(String(raw[0]).to_lower())
		var res_txt := res_m.get_string(1) if res_m != null else tag.sub(String(raw[0]), "", true).strip_edges().to_lower()
		var rs: String = {"win": "W", "loss": "L", "draw": "D"}.get(res_txt, "NC")
		var opp := tag.sub(String(raw[1]), "", true).strip_edges()
		var ev_parts := String(raw[2]).split("<br", false)
		var event := tag.sub(ev_parts[0], "", true).strip_edges()
		var day := date_of(tag.sub(String(raw[2]), " ", true))
		var how_parts := String(raw[3]).split("<br", false)
		var how := tag.sub(how_parts[0], "", true).strip_edges()
		if day == "" or opp == "":
			continue
		var it := _fight(day, rs, opp.uri_decode(), how, tag.sub(String(raw[4]), "", true), tag.sub(String(raw[5]), "", true), event, "title" in how.to_lower())
		fights.append(it[0])
		extra.append(it[1])
	return {"lutas": fights, "extra": extra, "fonte": "sherdog"} if not fights.is_empty() else {}


# --- Wikipedia ---------------------------------------------------------------------------------

static func _wiki_clean(t: String) -> String:
	var s := t
	s = RegEx.create_from_string("\\[\\[(?:[^\\]|]*\\|)?([^\\]]*)\\]\\]").sub(s, "$1", true)
	s = RegEx.create_from_string("(?s)<ref[^>]*/>|<ref[^>]*>.*?</ref>").sub(s, "", true)
	s = RegEx.create_from_string("(?s)<[^>]+>").sub(s, "", true)
	s = RegEx.create_from_string("^\\s*(?:align|style|rowspan|colspan)\\s*=\\s*[^|]*\\|").sub(s, "", true)
	s = RegEx.create_from_string("\\{\\{(?:nowrap|sort|small)\\|([^}]*)\\}\\}").sub(s, "$1", true)
	return s.replace("'''", "").replace("''", "").strip_edges()


## O {{dts}} e o {{Start date}} da tabela: "{{dts|2026|05|09}}", "{{dts|May 9, 2026}}".
static func _wiki_date(t: String) -> String:
	var nums := RegEx.create_from_string("\\{\\{\\s*(?:dts|start date|dda)[^}]*?\\|\\s*(\\d{4})\\s*\\|\\s*(\\d{1,2})\\s*\\|\\s*(\\d{1,2})").search(t.to_lower())
	if nums != null:
		return "%s-%02d-%02d" % [nums.get_string(1), int(nums.get_string(2)), int(nums.get_string(3))]
	var txt := RegEx.create_from_string("\\{\\{\\s*(?:dts|Dts)\\s*\\|([^}]*)\\}\\}").search(t)
	return date_of(txt.get_string(1) if txt != null else _wiki_clean(t))


## A tabela {{MMA record start}} do verbete (wikitexto): {lutas, extra}.
static func wiki(wikitext: String) -> Dictionary:
	var start := wikitext.find("{{MMA record start}}")
	if start < 0:
		start = wikitext.find("{{MMA record start")
	if start < 0:
		return {}
	var body := wikitext.substr(start)
	var end := body.find("{{end}}")
	if end < 0:
		end = body.find("|}")
	if end > 0:
		body = body.left(end)
	var fights: Array = []
	var extra: Array = []
	for chunk: String in body.split("\n|-"):
		var cells: Array = []
		for line: String in chunk.split("\n"):
			if not line.begins_with("|") or line.begins_with("|-") or line.begins_with("|}"):
				continue
			for part: String in line.substr(1).split("||"):
				cells.append(part)
		if cells.size() < 9:
			continue
		var res_txt := _wiki_clean(String(cells[0])).to_lower()
		var rs := "W" if "win" in res_txt else ("L" if "loss" in res_txt else ("D" if "draw" in res_txt else "NC"))
		var day := _wiki_date(String(cells[5]))
		var opp := _wiki_clean(String(cells[2]))
		if day == "" or opp == "":
			continue
		var how := _wiki_clean(String(cells[3]))
		var event := _wiki_clean(String(cells[4]))
		var notes := _wiki_clean(String(cells[9])) if cells.size() > 9 else ""
		var it := _fight(day, rs, opp, how, _wiki_clean(String(cells[6])), _wiki_clean(String(cells[7])), event,
			"championship" in notes.to_lower() or "title" in notes.to_lower())
		fights.append(it[0])
		extra.append(it[1])
	return {"lutas": fights, "extra": extra, "fonte": "wiki"} if not fights.is_empty() else {}


# --- O que o cartel mostra -----------------------------------------------------------------

## Põe em ordem, confere com o cartel do jogo e monta o item no formato de `lutas_ligas.json`.
## "" no `motivo` quando vale; senão por que foi recusado.
static func build_item(raw: Dictionary, cartel: Array, pais: String, champion: bool) -> Dictionary:
	var fights: Array = (raw.get("lutas", []) as Array).duplicate(true)
	var extra: Array = (raw.get("extra", []) as Array).duplicate(true)
	if fights.is_empty():
		return {"motivo": "sem lutas"}
	var order: Array = range(fights.size())
	order.sort_custom(func(a: int, b: int) -> bool: return String(fights[a][0]) < String(fights[b][0]))
	fights = order.map(func(i: int) -> Array: return fights[i])
	extra = order.map(func(i: int) -> Array: return extra[i])
	var w := fights.filter(func(f: Array) -> bool: return f[1] == "V").size()
	var l := fights.filter(func(f: Array) -> bool: return f[1] == "D").size()
	if cartel.size() >= 2:
		var cw := int(cartel[0])
		var cl := int(cartel[1])
		if w > cw + maxi(2, roundi(0.2 * cw)) or l > cl + maxi(2, roundi(0.35 * cl)):
			return {"motivo": "a lista passa do cartel (%d-%d contra %d-%d): pode ser outro atleta com o mesmo nome" % [w, l, cw, cl]}
		var full := (w + l) >= 0.8 * (cw + cl)
		var pe := String(raw.get("pais_espn", ""))
		if not full and pe != "" and String(COUNTRY_ALIAS.get(pe, pe)) != pais:
			return {"motivo": "lista parcial de outro país (%s)" % pe}
	var out := {"lutas": fights, "fonte": String(raw.get("fonte", "")), "baixado": Time.get_date_string_from_system()}
	for k: String in ["espn", "nasc", "altura", "envergadura", "equipe", "apelido", "pais_espn"]:
		if raw.has(k) and str(raw[k]) != "":
			out[k] = raw[k]
	var prof := profile_of(fights, extra, champion)
	out["rep"] = prof[0]
	if String(prof[1]) != "":
		out["perfil"] = prof[1]
	if String(prof[2]) != "":
		out["traco"] = prof[2]
	out["motivo"] = ""
	return out


## Repertório, pontos fortes e traço pelo cartel (o mesmo `profile_of` de `tools/lutas_ligas.py`).
## Queixo e coração saem numa régua fixa (a ferramenta usa o percentil do elenco inteiro).
static func profile_of(fights: Array, extra: Array, champion: bool) -> Array:
	var n := fights.size()
	var wins: Array = []
	var losses: Array = []
	for i in n:
		if fights[i][1] == "V":
			wins.append(i)
		elif fights[i][1] == "D":
			losses.append(i)
	var nw := maxi(1, wins.size())
	var ko_w := wins.filter(func(i: int) -> bool: return String(fights[i][3]) in ["KO", "TKO"])
	var sub_w := wins.filter(func(i: int) -> bool: return String(fights[i][3]) == "FIN")
	var dec_w := wins.filter(func(i: int) -> bool: return String(fights[i][3]) == "DEC")
	var ko_l := losses.filter(func(i: int) -> bool: return String(fights[i][3]) in ["KO", "TKO"]).size()
	var sub_l := losses.filter(func(i: int) -> bool: return String(fights[i][3]) == "FIN").size()
	var arms := {}
	var gnp := 0
	for i: int in ko_w:
		var a := String(extra[i][0]) if i < extra.size() else ""
		if a in STRIKE_ARMS:
			arms[a] = int(arms.get(a, 0)) + 1
		if i < extra.size() and String(extra[i][1]) == "chao":
			gnp += 1
	var subs := {}
	for i: int in sub_w:
		var s := String(extra[i][2]) if i < extra.size() else ""
		if s != "":
			subs[s] = int(subs.get(s, 0)) + 1
	var late := wins.filter(func(i: int) -> bool: return String(fights[i][3]) in ["KO", "TKO", "FIN"] and int(fights[i][5]) >= 3).size()
	var five := wins.filter(func(i: int) -> bool: return int(fights[i][5]) >= 4).size()
	var bounce := wins.filter(func(i: int) -> bool: return i > 0 and fights[i - 1][1] == "D").size()
	var belts := wins.filter(func(i: int) -> bool: return int(fights[i][8]) != 0).size()
	var fin := ko_w.size() + sub_w.size()
	var r1 := (ko_w + sub_w).filter(func(i: int) -> bool: return int(fights[i][5]) == 1).size()
	var rep := {"n": n}
	if not subs.is_empty():
		var s := {}
		for k: String in subs:
			s[k] = snappedf(1.5 * int(subs[k]), 0.1)
		rep["s"] = s
	var arm_keys: Array = arms.keys()
	arm_keys.sort_custom(func(a: String, b: String) -> bool: return int(arms[a]) > int(arms[b]))
	var gol := arm_keys.filter(func(a: String) -> bool: return int(arms[a]) >= 2 or float(arms[a]) / maxf(1.0, ko_w.size()) >= 0.25).slice(0, 3)
	if not gol.is_empty():
		rep["gol"] = gol
	var sub_keys: Array = subs.keys()
	sub_keys.sort_custom(func(a: String, b: String) -> bool: return int(subs[a]) > int(subs[b]))
	if not arm_keys.is_empty() and int(arms[arm_keys[0]]) >= 2:
		rep["sig"] = arm_keys[0]
	elif not sub_keys.is_empty() and int(subs[sub_keys[0]]) >= 2:
		rep["sig"] = sub_keys[0]
	if n >= 6:
		if sub_w.size() >= 3 and float(sub_w.size()) / nw >= 0.45:
			rep["j"] = "finalizador"
		elif gnp >= 3:
			rep["j"] = "pressao_chao"
		elif ko_w.size() >= 4 and float(ko_w.size()) / nw >= 0.6 and float(sub_w.size()) / nw < 0.2:
			rep["j"] = "nocauteador"
	var perfil: PackedStringArray = []
	if ko_w.size() >= 4 and float(ko_w.size()) / nw >= 0.5:
		perfil.append("potencia++" if ko_w.size() >= 8 and float(ko_w.size()) / nw >= 0.7 else "potencia+")
	if sub_w.size() >= 3 and float(sub_w.size()) / nw >= 0.35:
		perfil.append("finalizacao++" if sub_w.size() >= 6 and float(sub_w.size()) / nw >= 0.55 else "finalizacao+")
	var kicks := 0
	for a: String in ["chute_alto", "chute_corpo", "chute_baixo", "chute_giratorio"]:
		kicks += int(arms.get(a, 0))
	if kicks >= 2:
		perfil.append("chutes+")
	if int(arms.get("joelhada", 0)) + int(arms.get("cotovelada", 0)) + int(arms.get("joelhada_voadora", 0)) >= 2:
		perfil.append("clinch+")
	if gnp >= 2:
		perfil.append("por_cima+")
	var guard := 0
	for k: String in GUARD_SUBS:
		guard += int(subs.get(k, 0))
	if guard >= 2:
		perfil.append("por_baixo+")
	if dec_w.size() >= 4 and five >= 2:
		perfil.append("cardio+")
	if sub_l >= 3 and float(sub_l) / maxf(1.0, losses.size()) >= 0.4:
		perfil.append("def_finalizacao-")
	if ko_l >= 3 and float(ko_l) / maxf(1.0, n) >= 0.2:
		perfil.append("defesa-")
	var flashy := 0
	for a: String in FLASHY:
		flashy += int(arms.get(a, 0))
	var persona := ""
	if belts >= 3 or (champion and belts >= 2):
		persona = "frio"
	elif fin >= 6 and float(fin) / nw >= 0.75 and float(r1) / maxf(1.0, fin) >= 0.5:
		persona = "matador"
	elif flashy >= 1:
		persona = "showman"
	elif n >= 30:
		persona = "guerreiro"
	elif n >= 8 and float(dec_w.size()) / nw >= 0.7 and float(fin) / nw <= 0.2:
		persona = "cauteloso"
	elif n >= 8 and float(dec_w.size()) / nw >= 0.55 and float(wins.size()) / maxf(1.0, n) >= 0.75:
		persona = "estrategista"
	if n >= 4:
		# Régua fixa no lugar do percentil: 0 é o pior do elenco, 1 o melhor.
		rep["qx"] = snappedf(clampf(1.0 - ((ko_l + 0.5) / (n + 2.0)) / 0.35, 0.0, 1.0), 0.01)
		rep["cr"] = snappedf(clampf(((late + 1.5 * five + 0.5 * bounce) / (n + 2.0)) / 0.4, 0.0, 1.0), 0.01)
	return [rep, " ".join(perfil), persona]


# --- Na carreira -------------------------------------------------------------------------------

## A chave do atleta no arquivo das ligas ("Nome|Sobrenome").
static func key_of(f: Fighter) -> String:
	return String(f.vida.get("chave_ligas", "|".join(f.root_name())))


## Leva o histórico baixado para um atleta da carreira aberta: a carreira de verdade (RealBouts),
## o cartel acertado e o repertório, sem mexer nos atributos (como a migração da 3.23). Medidas e
## apelido entram só onde a ficha não tinha.
static func refine(f: Fighter, it: Dictionary) -> void:
	if String(f.vida.get("ufcstats", "")) != "":
		return
	f.vida["ligas"] = key_of(f)
	f.vida["web"] = String(it.get("fonte", ""))
	RealBouts.fit_record(f)
	if it.get("rep") is Dictionary:
		RealRep.apply(f, {"_rep": it["rep"]}, false)
	var bits := int(f.vida.get("medidas", 0))
	if it.has("altura") and (bits & 1) == 0:
		f.height_cm = int(it.altura)
		bits |= 1
	if it.has("envergadura") and (bits & 2) == 0:
		f.reach_cm = int(it.envergadura)
		bits |= 2
	f.vida["medidas"] = bits
	if f.nickname == "" and String(it.get("apelido", "")) != "":
		f.nickname = String(it.apelido).left(36)
	LeaguePast.rev += 1
