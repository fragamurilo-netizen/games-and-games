class_name RealBouts
extends RefCounted
## As lutas de verdade no UFC de cada atleta do Mundo real (`data/world/lutas_ufc.json`, feito por
## `tools/lutas_ufc.py` a partir do UFCStats). `PastFights` usa esta lista no lugar das lutas da liga
## reconstruídas: data, adversário, evento, método, round e tempo de verdade. As lutas fora do UFC
## continuam sorteadas, mas sempre antes da estreia (ou depois da saída, para quem deixou o UFC).
##
## Cada item do arquivo: [data AAAA-MM-DD, V/D/E/SR, adversário, método, detalhe, round, m:ss,
## evento, cinturão, identificador do adversário no UFCStats, categoria da luta]. 3.31: o cinturão
## diz o tipo (0 nenhum, 1 cinturão, 2 interino, 3 BMF, 4 final de torneio: TUF ou Road to UFC) e a
## categoria ("M70"...) separa a disputa numa categoria vizinha das defesas na dele.
##
## 3.23: quem é das outras ligas (PFL do elenco, ONE, KSW, Oktagon, ACA, RIZIN) tem a carreira
## da ESPN em `data/world/lutas_ligas.json` (feito por `tools/lutas_ligas.py`), pela chave
## "Nome|Sobrenome" da linha do elenco, guardada em `vida.ligas`. Mesmo formato de luta; o último
## campo é a chave do adversário quando ele também está no arquivo e a luta aparece dos dois lados.
## A ficha traz também nascimento, altura, envergadura, equipe, apelido e o que o cartel mostra
## (repertório, pontos fortes e um traço de personalidade), que `RealWorld._put` aplica.

const PATH := "res://data/world/lutas_ufc.json"
const LEAGUES_PATH := "res://data/world/lutas_ligas.json"
## 3.67: a carreira inteira de cada atleta real, da estreia à última luta (UFCStats, Sherdog e ESPN
## juntos por `tools/carreiras_montar.py`). Um texto por atleta, aberto só quando alguém o consulta.
const CAREERS_PATH := "res://data/world/carreiras.json"
const CAREER_METHODS := {"K": "KO", "T": "TKO", "F": "FIN", "D": "DEC", "E": "EMP", "S": "SR", "Q": "DQ"}
## Eventos que contam como circuito grande (o resto é regional). UFC é a liga (2).
const MAJOR := ["PFL", "Bellator", "ONE", "RIZIN", "Rizin", "KSW", "OKTAGON", "Oktagon", "ACA", "ACB", "Cage Warriors",
	"M-1", "LFA", "Strikeforce", "WEC", "PRIDE", "Pride", "DREAM", "BRAVE", "Brave", "UAE Warriors", "Invicta",
	"Fight Nights", "AMC Fight Nights", "Jungle Fight", "Titan FC", "ROAD FC", "Road FC", "Shooto", "Pancrase", "DEEP",
	"Eagle FC", "Hexagone", "ARES", "Ares", "Professional Fighters League", "Absolute Championship", "Dana White's Contender"]

static var _data: Dictionary = {}
static var _leagues: Dictionary = {}
static var _careers: Dictionary = {}
static var _opened: Dictionary = {}
static var _items: Dictionary = {}
static var _index_key := ""
static var _index: Dictionary = {}


static func _doc() -> Dictionary:
	if _data.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(DataDB.WorldMod.path_for(PATH))) if FileAccess.file_exists(DataDB.WorldMod.path_for(PATH)) else null
		_data = raw if raw is Dictionary else {"_": []}
	return _data


static func _ligas() -> Dictionary:
	if _leagues.is_empty():
		var raw_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(DataDB.WorldMod.path_for(LEAGUES_PATH))) if FileAccess.file_exists(DataDB.WorldMod.path_for(LEAGUES_PATH)) else null
		_leagues = raw_doc if raw_doc is Dictionary else {"_": {}}
	return _leagues


static func _career_doc() -> Dictionary:
	if _careers.is_empty():
		var path := DataDB.WorldMod.path_for(CAREERS_PATH)
		var raw_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_careers = raw_doc if raw_doc is Dictionary else {"a": {}, "ev": [], "de": []}
	return _careers


## A carreira de uma chave (`ufcstats` ou a chave das ligas), da estreia à última luta, no formato de
## `lutas_ufc.json`. A lista aberta fica guardada (quem lê não pode mudar as linhas).
static func career(key: String) -> Array:
	if key == "":
		return []
	if _opened.has(key):
		return _opened[key]
	var d := _career_doc()
	var text := String((d.get("a", {}) as Dictionary).get(key, ""))
	if text == "":
		return []
	var events: Array = d["ev"]
	var details: Array = d["de"]
	var out: Array = []
	for line: String in text.split(";", false):
		var c := line.split("~")
		if c.size() < 8:
			continue
		var day := c[0]
		out.append(["%s-%s-%s" % [day.left(4), day.substr(4, 2), day.substr(6, 2)], "SR" if c[1] == "S" else c[1], c[2],
			String(CAREER_METHODS.get(c[3], "DEC")), String(details[int(c[4])]), int(c[5]), c[6], String(events[int(c[7])]),
			int(c[8]) if c.size() > 8 else 0, c[10] if c.size() > 10 else "", c[9] if c.size() > 9 else ""])
	_opened[key] = out
	return out


## A carreira de `key` veio inteira do arquivo do Sherdog, da estreia à última luta (`p` guarda as
## que só têm o recorte do UFC ou da ESPN).
static func full(key: String) -> bool:
	var d := _career_doc()
	return (d.get("a", {}) as Dictionary).has(key) and not (d.get("p", []) as Array).has(key)


## A chave do atleta nas carreiras ("" para quem não é real).
static func key_of(f: Fighter) -> String:
	return String(f.vida.get("ufcstats", f.vida.get("ligas", "")))


## Há ficha das outras ligas para `key`? Sem abrir a lista de lutas.
static func has_league_item(key: String) -> bool:
	return _ligas().has(key) or (_career_doc().get("a", {}) as Dictionary).has(key) or not FightHistoryWeb.item(key).is_empty()


## Quantas lutas há na ficha das outras ligas, sem abrir a lista (a pesquisa mostra só o número).
static func league_count(key: String) -> int:
	var text := String((_career_doc().get("a", {}) as Dictionary).get(key, ""))
	var n := text.count(";") + 1 if text != "" else 0
	for it: Variant in [_ligas().get(key), FightHistoryWeb.item(key)]:
		if it is Dictionary:
			n = maxi(n, ((it as Dictionary).get("lutas", []) as Array).size())
	return n


static func league_nickname(key: String) -> String:
	var it: Variant = _ligas().get(key)
	return String((it as Dictionary).get("apelido", "")) if it is Dictionary else ""


## Solta as listas abertas na montagem do mundo (cada uma volta a abrir quando alguém a consulta).
static func release() -> void:
	_opened.clear()
	_items.clear()


## Índice offline. Fichas baixadas depois continuam acessíveis pelo atleta.
static func league_keys() -> Array:
	var keys := _ligas().duplicate()
	for k: String in (_career_doc().get("a", {}) as Dictionary):
		if k.contains("|"):
			keys[k] = true
	return keys.keys()


## A ficha da ESPN de quem é das outras ligas, pela chave "Nome|Sobrenome" do elenco ({} se não houver).
## 3.48: o histórico baixado no aparelho (`FightHistoryWeb`, botão "Buscar na internet") vale
## quando o arquivo do jogo não tem a pessoa ou tem menos lutas dela.
static func league_item(key: String) -> Dictionary:
	var v: Variant = _items.get(key)
	if not v is Dictionary:
		v = _ligas().get(key, {})
		if not v is Dictionary:
			v = {}
		var whole := career(key)
		if full(key) or whole.size() > ((v as Dictionary).get("lutas", []) as Array).size():
			v = (v as Dictionary).duplicate()
			v["lutas"] = whole
		_items[key] = v
	if MirrorWorld.active():
		return v
	var web := FightHistoryWeb.item(key)
	if not web.is_empty() and (web.get("lutas", []) as Array).size() > ((v as Dictionary).get("lutas", []) as Array).size():
		return web
	return v


## Depois de gravar um histórico da internet: o índice de adversários é refeito.
static func reload_user() -> void:
	_index_key = ""


## As lutas de verdade de um atleta real, da mais antiga para a mais nova ([] para os demais): as
## do UFC (UFCStats) ou, para quem é das outras ligas, a carreira da ESPN.
static func raw(f: Fighter) -> Array:
	if f == null or not RealWorld.is_real_fighter(f):
		return []
	var uid := String(f.vida.get("ufcstats", ""))
	if uid != "":
		var full := career(uid)
		if not full.is_empty():
			return full
		var v: Variant = _doc().get(uid, [])
		if v is Array and not (v as Array).is_empty():
			return v
	var lk := String(f.vida.get("ligas", ""))
	if lk != "":
		var l: Variant = league_item(lk).get("lutas", [])
		if l is Array:
			return l
	return []


## A lista cobre a carreira inteira (o cartel do elenco tem no máximo uma luta a mais).
static func complete(f: Fighter) -> bool:
	var n := raw(f).size()
	return n > 0 and n >= f.fights() - f.history.size() - 1


## Do UFC é a liga (2); PFL, Bellator, ONE, as europeias e as asiáticas grandes são circuito (1).
static func tier_of(event: String) -> int:
	if event == "Circuito internacional":
		return 1
	if event.begins_with("UFC") or event.begins_with("The Ultimate Fighter"):
		return 2
	for m: String in MAJOR:
		if event.begins_with(m) or event.contains(" " + m + " ") or event.begins_with("20") and event.contains(m):
			return 1
	return 0


static func has(f: Fighter) -> bool:
	return not raw(f).is_empty()


## A semana do jogo de uma data "AAAA-MM-DD".
static func week_of(day: String) -> int:
	var p := day.split("-")
	if p.size() < 3:
		return -99999
	return History._raw_week(int(p[0]), int(p[1]), int(p[2]))


## A semana da última luta no UFC (-99999 se não houver).
static func last_week(f: Fighter) -> int:
	var l := raw(f)
	return -99999 if l.is_empty() else week_of(String((l.back() as Array)[0]))


## Passagem registrada no arquivo publicado, mesmo antes do início da carreira.
static func ufc_passage(w: GameWorld, f: Fighter) -> bool:
	for b: Array in before_game(w, f):
		if tier_of(String(b[7])) == 2:
			return true
	return false


## As lutas de antes do jogo (semana negativa e antes da primeira luta dentro do jogo).
static func before_game(w: GameWorld, f: Fighter) -> Array:
	var cut := 0
	if not f.history.is_empty():
		cut = mini(cut, int((f.history[0] as Dictionary).get("week", 0)))
	var out: Array = []
	for b: Array in raw(f):
		var wk := week_of(String(b[0]))
		if wk < cut:
			out.append(b)
	return out


## Resultado e tipo de cada luta, como no cartel (`ko_w`, `sub_l`, `d`, `nc`...).
static func count_key(b: Array) -> String:
	var res := String(b[1])
	if res == "E":
		return "d"
	if res == "SR":
		return "nc"
	var m := String(b[3])
	var kind := "ko" if m in ["KO", "TKO"] else ("sub" if m == "FIN" else "dec")
	return kind + ("_w" if res == "V" else "_l")


## O adversário no mundo do jogo, pelo identificador do UFCStats ou pela chave do elenco das
## outras ligas (null se não estiver).
static func opponent(w: GameWorld, uid: String) -> Fighter:
	if uid == "":
		return null
	var key := "%d|%d" % [w.get_instance_id(), w.fighters.size()]
	if key != _index_key:
		_index.clear()
		for o: Fighter in w.fighters.values():
			var u := String(o.vida.get("ufcstats", ""))
			if u != "":
				_index[u] = o.id
			var lk := String(o.vida.get("ligas", ""))
			if lk != "":
				_index[lk] = o.id
		_index_key = key
	return w.fighter(int(_index.get(uid, -1))) if _index.has(uid) else null


## Os IDs, as chaves de ligas e o número de cada edição continuam ligados
## à mesma súmula. Só o que sai para a ficha usa nomes da carreira espelhada.
static func shown_event(event: String) -> String:
	if event == "":
		return ""
	# A edição da loja já traz só o nome da série e a edição.
	if Edition.store:
		return MirrorWorld.mask(event)
	# Os subtítulos dos eventos normalmente são sobrenomes isolados.
	# Preservar o nome da série e a edição sem expor esse texto livre.
	var head := event.get_slice(" - ", 0).get_slice(": ", 0).strip_edges()
	if head.contains(" vs") or head.contains(" x "):
		head = head.get_slice(" ", 0)
	var title := MirrorWorld.mask(head)
	if title == head:
		return I18n.t("Circuito internacional") if tier_of(event) > 0 else I18n.t("Circuito regional")
	return title


## Algumas fichas das ligas registram o evento sem identificar o rival.
## A linha precisa de um nome de apresentação, sem atribuir um ID fictício.
static func opponent_name(name: String) -> String:
	if name.strip_edges() == "" or name == "Adversário não identificado":
		return I18n.t("Adversário não identificado")
	return name


static func shown_bout(b: Array) -> Array:
	var view := b.duplicate()
	view[2] = opponent_name(MirrorWorld.rival(String(b[2])))
	view[7] = shown_event(String(b[7]))
	return view


## Uma luta do arquivo no formato de `Fighter.history` (como em `PastFights`).
static func entry(w: GameWorld, f: Fighter, b: Array) -> Dictionary:
	var wk := week_of(String(b[0]))
	var o := opponent(w, String(b[9]) if b.size() > 9 else "")
	var t := String(b[6]).split(":")
	var secs := 300.0
	if t.size() == 2 and t[0].is_valid_int() and t[1].is_valid_int():
		secs = float(int(t[0]) * 60 + int(t[1]))
	var method := String(b[3])
	if not method in ["KO", "TKO", "FIN", "DEC", "EMP", "SR", "DQ"]:
		method = "DEC"
	var kind := int(b[8]) if b.size() > 8 else 0
	var out := {"method": method, "detail": String(b[4]), "round": int(b[5]), "time": secs, "week": wk,
		"opp": o.id if o != null else -1, "opp_name": o.display_name() if o != null else opponent_name(String(b[2])),
		"opp_nation": o.nation if o != null else "", "res": String(b[1]), "event": String(b[7]), "tier": tier_of(String(b[7])),
		"title": kind == 1, "bout": -1, "past": true, "real": true,
		"event_date": String(b[0]), "event_clock": String(b[6]), "opp_uid": String(b[9]) if b.size() > 9 else ""}
	if MirrorWorld.ready() and MirrorWorld.is_mirror(w):
		if o == null:
			out["opp_name"] = opponent_name(MirrorWorld.rival(String(b[2])))
		out["event"] = shown_event(String(b[7]))
	if kind == 2:
		out["interim"] = true
	elif kind == 3:
		out["bmf"] = true
	elif kind == 4:
		out["final"] = true
	if b.size() > 10 and String(b[10]) != "":
		out["div"] = String(b[10])
	return out


## Quem ainda luta no UFC chega ao jogo com a última luta na data de verdade.
static func settle(f: Fighter) -> void:
	var lw := last_week(f)
	if lw > -99999 and lw < 0:
		f.last_fight_week = lw


## O cartel com as lutas de verdade dentro: cada tipo (nocaute, finalização, decisão) tem ao menos
## as que a lista mostra; o que sobra do total do elenco fica na proporção sorteada. Se a lista
## passa do total, vale a lista (a ESPN é mais nova). Com a carreira inteira na lista, a sequência
## de chegada é a dela.
static func fit_record(f: Fighter) -> void:
	var l := before_game(null, f)
	if l.is_empty():
		return
	var real := {"ko_w": 0, "sub_w": 0, "dec_w": 0, "ko_l": 0, "sub_l": 0, "dec_l": 0, "d": 0, "nc": 0}
	for b: Array in l:
		var k := count_key(b)
		real[k] = int(real[k]) + 1
	var r := f.record.duplicate()
	# A lista é a carreira inteira (o elenco tem no máximo uma luta a mais): vale o cartel dela.
	# A do Sherdog começa na estreia: vale mesmo quando o elenco conta uma ou outra a mais.
	# O cartel publicado pelo UFC que cobre a lista inteira continua valendo: o site às vezes conta
	# uma luta antiga que o arquivo não tem. Onde a lista passa dele, o site ficou para trás.
	var whole := full(key_of(f))
	var covered := f.vida.has("ufcstats") and int(r.w) >= int(real["ko_w"]) + int(real["sub_w"]) + int(real["dec_w"]) \
		and int(r.l) >= int(real["ko_l"]) + int(real["sub_l"]) + int(real["dec_l"]) and int(r.d) >= int(real["d"])
	if f.history.is_empty() and not covered and l.size() >= f.fights() - (4 if whole else 1):
		r = real.duplicate()
		r["w"] = int(real["ko_w"]) + int(real["sub_w"]) + int(real["dec_w"])
		r["l"] = int(real["ko_l"]) + int(real["sub_l"]) + int(real["dec_l"])
	for side: String in ["_w", "_l"]:
		var keys: Array = ["ko" + side, "sub" + side, "dec" + side]
		var total_key := "w" if side == "_w" else "l"
		var need := 0
		var pool := 0
		for k: String in keys:
			need += int(real[k])
			pool += maxi(0, int(r.get(k, 0)) - int(real[k]))
		var total := maxi(int(r.get(total_key, 0)), need)
		var rest := total - need
		var given := 0
		for k: String in keys:
			var add := 0
			if pool > 0:
				add = int(floor(float(rest) * float(maxi(0, int(r.get(k, 0)) - int(real[k]))) / float(pool)))
			r[k] = int(real[k]) + add
			given += add
		r[keys[2]] = int(r[keys[2]]) + rest - given
		r[total_key] = total
	r["d"] = maxi(int(r.get("d", 0)), int(real["d"]))
	r["nc"] = maxi(int(r.get("nc", 0)), int(real["nc"]))
	f.record = r
	if (whole or complete(f)) and f.history.is_empty():
		var run := 0
		var want := ""
		for i in range(l.size() - 1, -1, -1):
			var res := String((l[i] as Array)[1])
			if want == "":
				if not res in ["V", "D"]:
					break
				want = res
			if res != want:
				break
			run += 1
		f.streak = run if want == "V" else -run


## Saves de antes da 3.23 no Mundo real: quem é das outras ligas e tem ficha da ESPN recebe a
## carreira de verdade, o cartel acertado e o repertório (sem mexer em atributos).
static func migrate(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if not RealWorld.is_real_fighter(f) or f.vida.has("ligas") or f.vida.has("ufcstats"):
			continue
		var base := f.first + "|" + f.last
		if f.vida.has("espelho"):
			var full := MirrorWorld.original(f.first + " " + f.last)
			var split := full.find(" ")
			if split >= 0:
				base = full.left(split) + "|" + full.substr(split + 1)
		var lk := String(f.vida.get("chave_ligas", base))
		var it := league_item(lk)
		if it.is_empty():
			continue
		f.vida["ligas"] = lk
		fit_record(f)
		if not f.vida.has("rep") and it.get("rep") is Dictionary:
			RealRep.apply(f, {"_rep": it["rep"]}, false)
