class_name Houses
extends RefCounted
## As organizações fora do UFC por inteiro (3.65.0). No Mundo real, KSW, ACA, Oktagon, RIZIN,
## Cage Warriors, LFA e as outras 30 casas passam a ter o que só o UFC tinha: contrato por número
## de lutas, contratação, renovação e dispensa, ranking por categoria que muda pelo resultado,
## campeão com defesas contadas, interino, cinturão que fica vago com motivo e a linhagem inteira.
##
## Três níveis (data/world/casas.json):
## 1. KSW, Oktagon, ACA e RIZIN: contrato exclusivo; o UFC só leva quem está no fim dele.
## 2. Vitrines (Cage Warriors, LFA, Brave, Jungle Fight, CFFC...): exclusivo, com cláusula de saída
##    para o UFC. O campeão embalado vai embora e o cinturão fica vago.
## 3. Casas pequenas: elenco próprio, mas o atleta também luta fora.
##
## A casa do atleta continua em `Fighter.vida.liga_real` (RealOrgs.roster_code) e o cinturão linear
## em `GameWorld.cont_belts` (RealOrgs.belt_key). Aqui ficam o contrato (`vida.casa` = {n: lutas que
## faltam, s: semana, t: última proposta de cinturão}) e o livro de cada casa em `w.leagues.houses`:
## {rank: {div: [ids]}, reign: {div: reinado}, int: {div: reinado}, hist: {div: [reinados]},
## last: {div: semana}, moves: [...]}. ONE e PFL usam o mesmo livro; quem marca as lutas delas é
## Leagues. A linhagem de antes do jogo vem de data/world/cinturoes_ligas.json e não vai para o save.
##
## Nada aqui gasta `w.rng`: os sorteios saem de hash da semana e dos ids.

const VERSION := 1
const PATH := "res://data/world/casas.json"
const LINEAGE := "res://data/world/cinturoes_ligas.json"
## ONE e PFL: livro de cinturões, ranking e movimentações, sem contrato nem card por aqui.
const LEAGUE_OF := {"one": "zen", "pfl": "vfl"}
const RANK_KEEP := {1: 15, 2: 10, 3: 5}
## Semanas entre duas disputas do mesmo cinturão, por nível.
const TITLE_GAP := {1: 20, 2: 16, 3: 24}
## Sem defender nem ter luta marcada por este tempo, a casa tira o cinturão.
const STRIP := {1: 82, 2: 62, 3: 90}
## Campeão fora por tanto tempo abre disputa de interino.
const OUT_WEEKS := 18
## O quanto o UFC corre atrás do campeão de cada vitrine: LFA e Cage Warriors perdem quase todos em
## duas ou três defesas.
const PIPE := {"lfa": 0.4, "cw": 0.3, "cffc": 0.35, "fury": 0.35, "jungle": 0.25, "shooto": 0.25, "lux": 0.25, "uaew": 0.2, "eternal": 0.2,
	"ares": 0.2, "brave": 0.2, "roadfc": 0.15, "fen": 0.15, "efc": 0.15, "deep": 0.15}
const HIST_KEEP := 16
## Quanto do alvo de cada elenco as casas menores já têm no primeiro dia.
const FILL := 0.8
const MOVES_KEEP := {1: 60, 2: 40, 3: 16}
## Fora de um contrato novo por tanto tempo parado, o atleta exclusivo é cedido a outra noite.
const LOAN_IDLE := 34
const WHY := {
	"ufc": "assinou com o UFC", "perdeu": "perdeu o cinturão", "peso": "não bateu o peso",
	"aposentou": "se aposentou", "lesao": "lesão", "categoria": "mudou de categoria",
	"saiu": "deixou a organização", "inativo": "parado", "tirado": "perdeu o posto",
	"vago": "cinturão vago", "unificou": "unificou"}

## O mesmo motivo dentro de uma frase.
const WHY_NEWS := {"lesao": "se machucou", "inativo": "ficou tempo demais sem lutar", "vago": "deixou o posto", "unificou": "unificou o título", "tirado": "perdeu o posto"}

static var _doc := {}
static var _lines := {}
static var _index := {}
static var _index_key := ""
static var _rev := 0


# --- Dados ------------------------------------------------------------------------------------

static func active(w: GameWorld) -> bool:
	return w != null and w.event_counters.has("_circuitos_reais") and RealWorld.is_real(w)


static func data() -> Dictionary:
	if _doc.is_empty():
		_doc = DataDB._load(PATH).get("casas", {})
	return _doc


static func spec(code: String) -> Dictionary:
	return data().get(code, {})


static func codes() -> Array:
	return data().keys()


static func level_of(code: String) -> int:
	if LEAGUE_OF.has(code):
		return 1
	return int(spec(code).get("nivel", 3))


static func name_of(code: String) -> String:
	if code == "":
		return ""
	if LEAGUE_OF.has(code):
		return Leagues.short_of(String(LEAGUE_OF[code]))
	if code == "ufc":
		return Promotions.top_name()
	return RealOrgs.name_of_roster(code)


## Categorias com cinturão na casa.
static func divisions(w: GameWorld, code: String) -> Array:
	if LEAGUE_OF.has(code):
		return Leagues.spec(w, String(LEAGUE_OF[code])).get("divs", [])
	return (spec(code).get("alvo", {}) as Dictionary).keys()


static func book(w: GameWorld, code: String) -> Dictionary:
	if not w.leagues.has("houses"):
		w.leagues["houses"] = {}
	var all: Dictionary = w.leagues["houses"]
	if not all.has(code):
		all[code] = {"rank": {}, "reign": {}, "int": {}, "hist": {}, "last": {}, "moves": []}
	return all[code]


static func _hash(w: GameWorld, salt: Array) -> int:
	return absi(hash([w.seed, salt]))


static func _roll(w: GameWorld, salt: Array) -> float:
	return float(_hash(w, salt) % 10000) / 10000.0


# --- Elenco e contrato -------------------------------------------------------------------------

## A casa que tem o atleta sob contrato ("" sem casa; ONE e PFL ficam com Leagues).
static func of(w: GameWorld, f: Fighter) -> String:
	if f == null or not f.vida.has("casa"):
		return ""
	var code := RealOrgs.roster_code(w, f)
	return code if data().has(code) else ""


## Exclusivo: só luta nas noites da casa. Parado demais, sem adversário na categoria, é cedido.
static func exclusive(w: GameWorld, f: Fighter) -> bool:
	var code := of(w, f)
	return code != "" and level_of(code) <= 2 and w.week - maxi(f.last_fight_week, int(f.vida.casa.get("s", 0))) < LOAN_IDLE


static func contract_left(f: Fighter) -> int:
	return int((f.vida.get("casa", {}) as Dictionary).get("n", 0))


## Pode assinar com o UFC, o ONE ou a PFL agora? As quatro grandes só soltam no fim do contrato.
static func can_leave(w: GameWorld, f: Fighter) -> bool:
	var code := of(w, f)
	return code == "" or level_of(code) > 1 or contract_left(f) <= 0


static func block_text(w: GameWorld, f: Fighter) -> String:
	if can_leave(w, f):
		return ""
	return I18n.t("Contrato com o %s por mais %s.") % [name_of(of(w, f)), Fmt.plural(contract_left(f), "luta", "lutas")]


## A noite aceita o atleta? Quem é exclusivo só luta em casa, no Contender Series ou no UFC.
static func event_ok(w: GameWorld, ev: FightEvent, f: Fighter) -> bool:
	if ev.tier >= 2 or ev.kind != "" or not active(w) or not exclusive(w, f):
		return true
	return RealOrgs.host_code(ev) == of(w, f)


## {código: {categoria: [atletas]}} da semana. Refeito quando alguém entra ou sai.
static func _by_house(w: GameWorld) -> Dictionary:
	var key := "%d:%d:%d:%d" % [w.get_instance_id(), w.week, _rev, w.fighters.size()]
	if key == _index_key:
		return _index
	_index = {}
	_index_key = key
	for f: Fighter in w.fighters.values():
		if f.retired:
			continue
		var code := RealOrgs.roster_code(w, f)
		if code == "" or code == "ufc":
			continue
		if not _index.has(code):
			_index[code] = {}
		var by: Dictionary = _index[code]
		if not by.has(f.division):
			by[f.division] = []
		(by[f.division] as Array).append(f)
	return _index


static func dirty() -> void:
	_rev += 1


static func roster(w: GameWorld, code: String, div: String = "") -> Array:
	var by: Dictionary = _by_house(w).get(code, {})
	var out: Array = []
	for d: String in by:
		if div == "" or d == div:
			# O índice é da semana: quem saiu depois dele não conta.
			out.append_array((by[d] as Array).filter(func(f: Fighter) -> bool: return not f.retired and f.division == d))
	return out


static func log_move(w: GameWorld, code: String, f: Fighter, kind: String, why: String, other: String = "") -> void:
	if not active(w) or f == null or not (data().has(code) or LEAGUE_OF.has(code)):
		return
	var rows: Array = book(w, code)["moves"]
	rows.push_front({"id": f.id, "n": f.display_name(), "w": w.week, "div": f.division, "k": kind, "r": why, "x": other})
	var keep := int(MOVES_KEEP[level_of(code)])
	if rows.size() > keep:
		rows.resize(keep)


## "Veio do LFA", "Foi para o UFC" ou o motivo, quando não há outra casa.
static func move_text(m: Dictionary) -> String:
	var other := name_of(String(m.get("x", "")))
	if other != "":
		return I18n.t("Veio do %s" if String(m.k) == "in" else "Foi para o %s") % other
	var why := I18n.t(String(m.get("r", "")))
	return why.left(1).to_upper() + why.substr(1)


static func movements(w: GameWorld, code: String) -> Array:
	return (((w.leagues.get("houses", {}) as Dictionary).get(code, {}) as Dictionary).get("moves", []) as Array)


## Assina com a casa. `n` = lutas do contrato (0: o padrão do nível).
static func join(w: GameWorld, f: Fighter, code: String, why: String = "", n: int = 0) -> void:
	if f == null or f.retired or not data().has(code):
		return
	var from := RealOrgs.roster_code(w, f)
	if from == code and f.vida.has("casa"):
		return
	if from != "" and from != code:
		leave(w, f, code, "saiu")
	f.vida["liga_real"] = code
	f.vida["casa"] = {"n": n if n > 0 else (3 + _hash(w, [f.id, w.week, "contrato"]) % (3 if level_of(code) == 1 else 2)), "s": w.week}
	f.vida.erase("casa_ex")
	dirty()
	log_move(w, code, f, "in", why, from)
	_mark_destination(w, f, code)
	if level_of(code) <= 2 and (w.is_user_fighter(f) or w.is_followed(f) or (f.promo.has("ex") and f.popularity >= 40.0) or f.level() >= 74):
		w.add_news("liga", "%s assina com o %s%s." % [f.display_name(), name_of(code), (" depois de sair do %s" % Promotions.top_name()) if f.promo.has("ex") and w.week - int(f.promo.ex) < 60 else ""], [f.id], w.is_user_fighter(f))


## A saída do UFC mostra para onde o atleta foi.
static func _mark_destination(w: GameWorld, f: Fighter, code: String) -> void:
	for row: Dictionary in w.event_counters.get("_ufc_moves", []):
		if int(row.id) == f.id and String(row.kind) == "saida":
			if not row.has("x"):
				row["x"] = code
			return


## Deixa a casa. `to`: código do destino ("ufc", "pfl", "ksw"...) ou "" quando fica livre.
static func leave(w: GameWorld, f: Fighter, to: String, why: String) -> void:
	var code := String(f.vida.get("liga_real", ""))
	if not data().has(code) or not f.vida.has("casa"):
		f.vida.erase("casa")
		return
	_vacate(w, code, f, "ufc" if to == "ufc" else why)
	f.vida.erase("casa")
	f.vida.erase("liga_real")
	f.vida["casa_ex"] = {"o": code, "w": w.week}
	log_move(w, code, f, "out", why, to)
	dirty()
	# A luta marcada na casa cai junto (a do UFC já é da organização nova).
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada" and RealOrgs.host_code(w.event(b.event_id)) == code:
		Career.cancel_bout(w, b, "%s deixou o %s" % [f.display_name(), name_of(code)], f.id)


# --- Cinturões ----------------------------------------------------------------------------------

static func code_of_belt(belt: String) -> String:
	if belt.begins_with(RealOrgs.BELT_PREFIX):
		return belt.trim_prefix(RealOrgs.BELT_PREFIX)
	for code: String in RealOrgs.CONFED_BELT:
		if RealOrgs.CONFED_BELT[code] == belt:
			return code
	return ""


## O que vai em `Bout.belt` (a confederação nas seis casas continentais, "regional/<código>" nas outras).
static func belt_of(code: String) -> String:
	return String(RealOrgs.CONFED_BELT.get(code, RealOrgs.BELT_PREFIX + code))


## Nome da casa de um cinturão, para os textos.
static func belt_house(w: GameWorld, belt: String) -> String:
	var nm := name_of(code_of_belt(belt)) if active(w) else ""
	return nm if nm != "" else Promotions.circuit_name(belt)


static func champion(w: GameWorld, code: String, div: String) -> Fighter:
	if LEAGUE_OF.has(code):
		return Leagues.champion(w, String(LEAGUE_OF[code]), div)
	return RealOrgs.champion(w, code, div)


static func interim(w: GameWorld, code: String, div: String) -> Fighter:
	var r: Dictionary = (book(w, code)["int"] as Dictionary).get(div, {})
	var f := w.fighter(int(r.get("id", -1)))
	return f if f != null and not f.retired and f.division == div and RealOrgs.roster_code(w, f) == code else null


## Tem o cinturão linear ou interino de uma casa de nível 1 ou 2.
static func holds_belt(w: GameWorld, f: Fighter) -> bool:
	if f == null:
		return false
	var code := RealOrgs.roster_code(w, f)
	if not data().has(code) or level_of(code) > 2:
		return false
	return champion(w, code, f.division) == f or interim(w, code, f.division) == f


## O campeão já chamou a atenção do UFC? Cada defesa é uma chance nova.
static func called_up(w: GameWorld, f: Fighter) -> bool:
	var code := RealOrgs.roster_code(w, f)
	var r := reign_of(w, code, f.division)
	return _roll(w, [f.id, code, int(r.get("s", 0)), int(r.get("d", 0)), "chamado"]) < float(PIPE.get(code, 0.15 if level_of(code) == 3 else 0.25))


static func reign_of(w: GameWorld, code: String, div: String, is_interim := false) -> Dictionary:
	return (book(w, code)["int" if is_interim else "reign"] as Dictionary).get(div, {})


static func _new_reign(w: GameWorld, f: Fighter, beaten: Fighter, ev_name: String) -> Dictionary:
	return {"id": f.id, "n": f.display_name(), "na": f.nation, "s": w.week, "d": 0, "v": beaten.display_name() if beaten != null else "", "e": ev_name}


static func _close(w: GameWorld, code: String, div: String, why: String, is_interim := false, extra: String = "") -> void:
	var st := book(w, code)
	var box: Dictionary = st["int" if is_interim else "reign"]
	if not box.has(div):
		return
	var r: Dictionary = box[div]
	box.erase(div)
	r["f"] = w.week
	r["m"] = why
	if extra != "":
		r["x"] = extra
	if is_interim:
		r["i"] = 1
	if not (st["hist"] as Dictionary).has(div):
		st["hist"][div] = []
	var h: Array = st["hist"][div]
	h.push_front(r)
	if h.size() > HIST_KEEP:
		h.resize(HIST_KEEP)


## O campeão deixa o posto: o interino sobe, se houver.
static func _vacate(w: GameWorld, code: String, f: Fighter, why: String) -> void:
	var st := book(w, code)
	for div: String in (st["int"] as Dictionary).keys():
		if int(st["int"][div].get("id", -1)) == f.id:
			_close(w, code, div, why, true)
	for div: String in (st["reign"] as Dictionary).keys():
		if int(st["reign"][div].get("id", -1)) == f.id:
			_close(w, code, div, why)
			if not LEAGUE_OF.has(code):
				w.cont_belts.erase(RealOrgs.belt_key(code, div))
			if level_of(code) <= 2 and not LEAGUE_OF.has(code):
				w.add_news("cinturao", "O cinturão dos %s do %s está vago: %s %s." % [Matchmaker.division_name(div, true), name_of(code), f.display_name(), I18n.t(String(WHY_NEWS.get(why, WHY.get(why, why))))], [f.id], w.is_user_fighter(f))
			_promote(w, code, div)


static func _promote(w: GameWorld, code: String, div: String) -> void:
	var it := interim(w, code, div)
	if it == null or LEAGUE_OF.has(code):
		return
	var old: Dictionary = book(w, code)["int"][div]
	_close(w, code, div, "unificou", true)
	var r := _new_reign(w, it, null, "")
	r["d"] = int(old.get("d", 0))
	book(w, code)["reign"][div] = r
	w.cont_belts[RealOrgs.belt_key(code, div)] = it.id
	if level_of(code) <= 2:
		w.add_news("cinturao", "%s passa de interino a campeão do %s (%s)." % [it.display_name(), name_of(code), Matchmaker.division_name(div, true)], [it.id], w.is_user_fighter(it))


## Por que o dono do cinturão deixou de valer.
static func _lost_why(w: GameWorld, code: String, f: Fighter, div: String) -> String:
	if f == null or f.retired:
		return "aposentou"
	if Promotions.on_roster(w, f):
		return "ufc"
	if RealOrgs.roster_code(w, f) != code:
		return "saiu"
	if f.division != div:
		return "categoria"
	return "vago"


## Toda semana: o livro acompanha os cinturões, seja qual for a rotina que mexeu neles.
static func _sync_belts(w: GameWorld) -> void:
	for code: String in codes() + LEAGUE_OF.keys():
		var st := book(w, code)
		for div: String in divisions(w, code):
			var key := RealOrgs.belt_key(code, div)
			var held := champion(w, code, div)
			var r: Dictionary = st["reign"].get(div, {})
			var rid := int(r.get("id", -1))
			if held == null and not LEAGUE_OF.has(code):
				if w.cont_belts.has(key):
					w.cont_belts.erase(key)
				if rid >= 0:
					var gone := w.fighter(rid)
					_close(w, code, div, _lost_why(w, code, gone, div))
					_promote(w, code, div)
				continue
			if held == null:
				if rid >= 0:
					_close(w, code, div, _lost_why(w, code, w.fighter(rid), div))
				continue
			if rid != held.id:
				if rid >= 0:
					_close(w, code, div, "perdeu" if RealOrgs.roster_code(w, w.fighter(rid)) == code else _lost_why(w, code, w.fighter(rid), div))
				st["reign"][div] = _new_reign(w, held, null, "")
		for div: String in (st["int"] as Dictionary).keys():
			if interim(w, code, div) == null:
				_close(w, code, div, _lost_why(w, code, w.fighter(int(st["int"][div].get("id", -1))), div), true)


## Resultado de uma luta de cinturão da casa (Promotions.after_fight).
static func settle(w: GameWorld, b: Bout, winner: int) -> void:
	var code := code_of_belt(b.belt)
	if code == "":
		return
	var st := book(w, code)
	var div := b.division
	var key := RealOrgs.belt_key(code, div)
	var missed: Array = b.weigh.get("missed", []).map(func(x: Variant) -> int: return int(x))
	var before := int(w.cont_belts.get(key, -1))
	if champion(w, code, div) == null:
		before = -1
	st["last"][div] = w.week
	if before in missed:
		# Fora do peso, o campeão perde a posse na balança.
		_close(w, code, div, "peso")
		w.cont_belts.erase(key)
		w.add_news("cinturao", "%s não bate o peso e perde o cinturão do %s." % [w.fighter(before).display_name(), name_of(code)], [before], w.is_user_fighter(w.fighter(before)))
		before = -1
	if b.result.get("method") == "SR" or b.result.get("overturned", false):
		return
	var wf := w.fighter(winner)
	var box: Dictionary = st["int" if b.belt_interim and before >= 0 else "reign"]
	if winner < 0:
		# Empate: quem tinha o cinturão fica com ele.
		if before >= 0 and b.has(before) and st["reign"].has(div):
			st["reign"][div]["d"] = int(st["reign"][div].get("d", 0)) + 1
		return
	if wf == null or winner in missed or RealOrgs.roster_code(w, wf) != code:
		return
	var lf := w.fighter(b.other(winner))
	var ev := w.event(b.event_id)
	var ev_name := ev.name if ev != null else ""
	var mine := w.is_user_fighter(wf) or w.is_user_fighter(lf)
	var div_text := Matchmaker.division_name(div, true)
	if before == winner:
		var r: Dictionary = st["reign"].get(div, {})
		if r.is_empty():
			r = _new_reign(w, wf, lf, ev_name)
			st["reign"][div] = r
		r["d"] = int(r.get("d", 0)) + 1
		r["u"] = lf.display_name()
		_unify(w, code, div, lf, "perdeu")
		w.add_news("cinturao", "%s defende o cinturão do %s (%s) contra %s: %s." % [wf.display_name(), name_of(code), div_text, lf.display_name(), Fmt.plural(int(r["d"]), "defesa", "defesas")], [wf.id, lf.id], mine)
		return
	if b.belt_interim and before >= 0:
		if box.has(div):
			_close(w, code, div, "perdeu", true)
		box[div] = _new_reign(w, wf, lf, ev_name)
		w.add_news("cinturao", "%s vence %s e é interino do %s (%s)." % [wf.display_name(), lf.display_name(), name_of(code), div_text], [wf.id, lf.id], mine)
		return
	if before >= 0:
		_close(w, code, div, "perdeu", false, wf.display_name())
	w.cont_belts[key] = winner
	st["reign"][div] = _new_reign(w, wf, lf, ev_name)
	_unify(w, code, div, lf, "perdeu")
	_unify(w, code, div, wf, "unificou")
	w.add_news("cinturao", "%s vence %s e é %s do %s (%s)." % [wf.display_name(), lf.display_name(), "a nova campeã" if wf.is_female() else "o novo campeão", name_of(code), div_text], [wf.id, lf.id], mine)


static func _unify(w: GameWorld, code: String, div: String, f: Fighter, why: String) -> void:
	var r := reign_of(w, code, div, true)
	if f != null and int(r.get("id", -1)) == f.id:
		_close(w, code, div, why, true)


## A disputa da casa quando dois atletas dela se encontram fora da rotina de cinturão (proposta do
## jogador, por exemplo): só vale se o campeão estiver na luta.
static func belt_for(w: GameWorld, code: String, a: Fighter, b: Fighter) -> bool:
	var champ := champion(w, code, a.division)
	return champ != null and (champ == a or champ == b)


# --- Linhagem de antes do jogo -----------------------------------------------------------------

static func _week_of_date(d: String) -> int:
	var p := d.split("-")
	return History._raw_week(int(p[0]), int(p[1]), int(p[2])) if p.size() == 3 else -1


static func _key(s: String) -> String:
	return RealPhotos.slug(s, "").replace("-", "").to_lower()


## Os reinados reais da casa na categoria, do mais novo para o mais antigo.
static func real_lineage(code: String, div: String) -> Array:
	if _lines.is_empty():
		_lines = DataDB._load(LINEAGE).get("casas", {})
	var rows: Array = (_lines.get(code, {}) as Dictionary).get(div, [])
	var out := rows.duplicate()
	out.reverse()
	return out


## Todos os reinados: os da carreira e os de antes dela, no mesmo formato.
static func lineage(w: GameWorld, code: String, div: String) -> Array:
	var st := book(w, code)
	var out: Array = []
	for pair: Array in [["reign", false], ["int", true]]:
		var r: Dictionary = (st[pair[0]] as Dictionary).get(div, {})
		if not r.is_empty():
			var x := r.duplicate()
			if pair[1]:
				x["i"] = 1
			out.append(x)
	out.append_array(st["hist"].get(div, []))
	# O reinado que já vinha de antes aparece uma vez só, com as defesas da carreira.
	var open_names := {}
	for r: Dictionary in out:
		if int(r.get("s", 0)) < 0:
			open_names[_key(String(r.get("n", "")))] = true
	var newer := ""
	for real: Dictionary in real_lineage(code, div):
		var beaten_by := newer
		if int(real.get("i", 0)) == 0:
			newer = String(real.n)
		if not real.has("f") and open_names.has(_key(String(real.n))):
			continue
		var x := {"n": MirrorWorld.mask(String(real.n)) if MirrorWorld.is_mirror(w) else String(real.n), "na": String(real.get("p", "")), "s": _week_of_date(String(real.d)), "d": (real.get("def", []) as Array).size(),
			"v": String(real.get("v", "")), "e": String(real.e), "m": String(real.get("m", "vago")), "f": _week_of_date(String(real.get("f", "2026-12-21"))), "pre": 1}
		if int(real.get("i", 0)) == 1:
			x["i"] = 1
		elif String(x.m) == "perdeu" and beaten_by != "":
			x["x"] = MirrorWorld.mask(beaten_by) if MirrorWorld.is_mirror(w) else beaten_by
		out.append(x)
	return out


# --- Ranking ------------------------------------------------------------------------------------

## A fila da casa na categoria, sem o campeão, da primeira posição em diante.
static func ranking(w: GameWorld, code: String, div: String) -> Array:
	var st := book(w, code)
	if not st["rank"].has(div):
		_fit_rank(w, code, div)
	return (st["rank"].get(div, []) as Array).map(func(x: Variant) -> int: return int(x))


## 0 = campeão, 1 = primeiro da fila, -1 = fora do ranking publicado.
static func rank_of(w: GameWorld, f: Fighter) -> int:
	var code := RealOrgs.roster_code(w, f)
	if code == "" or code == "ufc":
		return -1
	if champion(w, code, f.division) == f:
		return 0
	var pos := ranking(w, code, f.division).find(f.id)
	return pos + 1 if pos >= 0 and pos < int(RANK_KEEP[level_of(code)]) else -1


static func _worth(w: GameWorld, f: Fighter) -> float:
	return f.rating + clampi(f.streak, -2, 4) * 8.0


## Tira quem saiu e põe quem chegou. Quem chega entra pelo nível, nunca acima do quinto lugar.
static func _fit_rank(w: GameWorld, code: String, div: String) -> void:
	var st := book(w, code)
	var champ := champion(w, code, div)
	var here := {}
	for f: Fighter in roster(w, code, div):
		if f != champ and f.is_pro():
			here[f.id] = f
	var first: bool = not st["rank"].has(div)
	var lst: Array = []
	for v: Variant in st["rank"].get(div, []):
		if here.has(int(v)):
			lst.append(int(v))
	var new: Array = here.keys().filter(func(id: int) -> bool: return not lst.has(id))
	new.sort_custom(func(a: int, b: int) -> bool:
		var x := _worth(w, here[a])
		var y := _worth(w, here[b])
		return x > y if x != y else a < b)
	if first:
		st["rank"][div] = new
		return
	for id: int in new:
		var mine := _worth(w, here[id])
		var at := lst.size()
		while at > 5 and _worth(w, here[lst[at - 1]]) < mine:
			at -= 1
		if at <= 5:
			at = mini(lst.size(), 5)
		lst.insert(at, id)
	# Parado há mais de um ano escorrega uma posição por mês.
	if w.week % 4 == 0:
		for i in range(lst.size() - 2, -1, -1):
			var f: Fighter = here[lst[i]]
			if w.week - f.last_fight_week > 52 and f.last_fight_week > 0:
				lst[i] = lst[i + 1]
				lst[i + 1] = f.id
	st["rank"][div] = lst


static func _rank_result(w: GameWorld, code: String, b: Bout, winner: int, champ_before: int) -> void:
	if winner < 0 or b.result.get("method") == "SR" or b.result.get("overturned", false):
		return
	var st := book(w, code)
	if not st["rank"].has(b.division):
		_fit_rank(w, code, b.division)
	var lst: Array = ranking(w, code, b.division)
	var loser := b.other(winner)
	var finish := String(b.result.get("method", "")) in ["KO", "TKO", "FIN"]
	st["rank"][b.division] = Rankings.shifted(w, lst, champ_before, winner, loser, finish, Rankings._close(b.result), b.belt != "" and not b.belt_interim, b.division)
	_fit_rank(w, code, b.division)


# --- Depois da luta -----------------------------------------------------------------------------

## Chamado por Promotions.after_fight em toda luta fora do UFC, com o histórico já escrito.
static func after_fight(w: GameWorld, b: Bout, winner: int) -> void:
	if not active(w):
		return
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var ca := RealOrgs.roster_code(w, fa)
	var cb := RealOrgs.roster_code(w, fb)
	var code := ca if ca == cb else ""
	var champ_before := -1
	if code != "" and code != "ufc":
		var c := champion(w, code, b.division)
		champ_before = c.id if c != null else -1
	if b.belt != "" and not LEAGUE_OF.has(code):
		settle(w, b, winner)
	elif b.lg == "zen:t":
		_league_title(w, "one", b, winner)
	elif b.lg == "vfl:f":
		_league_title(w, "pfl", b, winner)
	if code != "" and code != "ufc":
		_rank_result(w, code, b, winner, champ_before)
	for f: Fighter in [fa, fb]:
		if f == null or f.retired or of(w, f) == "":
			continue
		var home := of(w, f)
		var ev := w.event(b.event_id)
		if ev != null and RealOrgs.host_code(ev) == home:
			f.vida.casa["n"] = contract_left(f) - 1
		if contract_left(f) <= 0:
			_expired(w, f, home)
		elif f.streak <= -3 and level_of(home) <= 2 and not w.is_user_fighter(f) and champion(w, home, f.division) != f:
			# Três derrotas seguidas: a casa dispensa antes do fim.
			if _roll(w, [f.id, w.week, "dispensa"]) < (0.45 if f.streak == -3 else 0.8):
				leave(w, f, "", "dispensado")


## O cinturão do ONE e o título da temporada da PFL são decididos em Leagues; aqui entram a
## defesa e a troca de dono no livro.
static func _league_title(w: GameWorld, code: String, b: Bout, winner: int) -> void:
	if winner < 0:
		return
	var st := book(w, code)
	st["last"][b.division] = w.week
	var wf := w.fighter(winner)
	var lf := w.fighter(b.other(winner))
	var ev := w.event(b.event_id)
	var r: Dictionary = st["reign"].get(b.division, {})
	if int(r.get("id", -1)) == winner:
		r["d"] = int(r.get("d", 0)) + 1
		r["u"] = lf.display_name()
		return
	if not r.is_empty():
		var old := w.fighter(int(r.id))
		_close(w, code, b.division, "perdeu" if old != null and RealOrgs.roster_code(w, old) == code else _lost_why(w, code, old, b.division), false, wf.display_name())
	st["reign"][b.division] = _new_reign(w, wf, lf, ev.name if ev != null else "")


## O contrato acabou: o UFC pode chamar quem embalou, a casa renova ou dispensa.
static func _expired(w: GameWorld, f: Fighter, code: String) -> void:
	if w.is_user_fighter(f):
		_offer_user(w, f, code, true)
		return
	var lvl := level_of(code)
	var champ := champion(w, code, f.division) == f or interim(w, code, f.division) == f
	if f.bout_id < 0 and not w.is_president() and Promotions.expanded(w) and f.streak >= 2 and w.age_of(f) <= 36 and Promotions.openings(w, f.division) > 0:
		if Promotions.prospect_score(w, f) >= (66.0 if champ else 70.0) and _roll(w, [f.id, w.week, "mercado"]) < (0.55 if champ else 0.4):
			Promotions._offer(w, f, "cinturao" if champ else "olheiro")
			if Promotions.on_roster(w, f):
				return
	var last := 0
	var losses := 0
	for i in range(f.history.size() - 1, maxi(-1, f.history.size() - 5), -1):
		last += 1
		if String(f.history[i].get("res", "")) == "D":
			losses += 1
	var ranked := rank_of(w, f)
	var stay := 0.93
	if champ:
		stay = 1.0
	elif f.streak <= -2:
		stay = 0.25 if ranked < 0 else 0.6
	elif losses * 2 > last:
		stay = 0.45 if ranked < 0 else 0.75
	if w.age_of(f) >= 37 and f.streak < 0:
		stay -= 0.3
	if _roll(w, [f.id, w.week, "renova"]) < stay:
		f.vida["casa"]["n"] = 3 + _hash(w, [f.id, w.week, "novo contrato"]) % (3 if lvl == 1 else 2)
		if ranked >= 0:
			log_move(w, code, f, "re", "renovou")
	else:
		leave(w, f, "", "contrato não renovado")


# --- Mercado ------------------------------------------------------------------------------------

## Quem pode assinar com uma casa agora.
static func _free(w: GameWorld, f: Fighter) -> bool:
	if f.retired or not f.is_pro() or f.bout_id >= 0 or Promotions.on_roster(w, f) or Leagues.signed(f) or Rival.signed(f) or Reality.busy(f) or Doping.suspended(f):
		return false
	return w.age_of(f) <= 39 and w.week - int((f.vida.get("casa_ex", {}) as Dictionary).get("w", -99)) >= 6


## Quem tem casa só muda em boa fase e no fim do contrato.
static func _movable(w: GameWorld, f: Fighter) -> bool:
	if not f.vida.has("casa"):
		return true
	var code := String(f.vida.get("liga_real", ""))
	if f.streak < 2 or level_of(code) == 1 or contract_left(f) > 1:
		return false
	# Campeão de vitrine não larga o cinturão sem defender: a casa grande espera pelo menos uma defesa.
	return champion(w, code, f.division) != f or int(reign_of(w, code, f.division).get("d", 0)) >= 1


## Nota de um atleta para a casa: nível, embalo, origem e, nas grandes, o nome que veio do UFC.
static func _wants(w: GameWorld, f: Fighter, code: String, sp: Dictionary, bar: float) -> float:
	var lvl := int(sp.nivel)
	var from := of(w, f)
	var skill := float(f.level())
	if from != "":
		if level_of(from) <= lvl or not _movable(w, f):
			return -1.0
	if skill < bar - (7.0 if lvl == 1 else 11.0) and not (lvl > 1 and f.fights() < 6):
		return -1.0
	var sc := skill + clampi(f.streak, -3, 4) * 1.8 + minf(8.0, f.popularity * 0.12)
	var home: Array = sp.paises
	if f.nation in home:
		sc += 16.0 if home[0] == f.nation else 12.0
	elif Promotions.circuit_of(f) == Promotions.circuit_of_nation(String(home[0])):
		sc += 5.0
	elif lvl > 1:
		sc -= 8.0
	if f.promo.has("ex"):
		sc += 14.0 * float(sp.get("ex", 0.0)) - 3.0
	if String((f.vida.get("casa_ex", {}) as Dictionary).get("o", "")) == code:
		sc += -10.0 if w.week - int(f.vida.casa_ex.w) < 26 else 4.0
	var age := w.age_of(f)
	if age > 33:
		sc -= float(age - 33) * (2.0 if lvl == 1 else 3.5)
	return sc + _roll(w, [f.id, code, w.week]) * 6.0


## Mensal: cada casa repõe o elenco. As grandes escolhem primeiro; as vitrines puxam as promessas
## da região; as pequenas dão a primeira chance.
static func month(w: GameWorld) -> void:
	if not active(w):
		return
	var pool := {}
	for f: Fighter in w.fighters.values():
		if not f.retired and f.is_pro() and not w.is_user_fighter(f) and _movable(w, f) and _free(w, f):
			if not pool.has(f.division):
				pool[f.division] = []
			(pool[f.division] as Array).append(f)
	var order := codes()
	order.sort_custom(func(a: String, b: String) -> bool:
		var la := level_of(a)
		var lb := level_of(b)
		return la < lb if la != lb else _hash(w, [a, w.week]) < _hash(w, [b, w.week]))
	for code: String in order:
		var sp := spec(code)
		var goal: Dictionary = sp.alvo
		for div: String in goal:
			var have := roster(w, code, div)
			var need := int(goal[div]) - have.size()
			if need <= 0:
				_trim_roster(w, code, div, have, int(goal[div]))
				continue
			var levels := have.map(func(f: Fighter) -> float: return float(f.level()))
			levels.sort()
			var bar := float(levels[levels.size() / 2]) if levels.size() >= 4 else (62.0 if int(sp.nivel) == 1 else (56.0 if int(sp.nivel) == 2 else 48.0))
			var cands: Array = []
			for f: Fighter in pool.get(div, []):
				if RealOrgs.roster_code(w, f) == code:
					continue
				var sc := _wants(w, f, code, sp, bar)
				if sc > 0.0:
					cands.append([sc, f])
			cands.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] if x[0] != y[0] else x[1].id < y[1].id)
			var room := mini(need, 3 if need > int(goal[div]) / 2 else 2)
			for it: Array in cands.slice(0, room):
				var f: Fighter = it[1]
				var from := of(w, f)
				var why := "subiu de casa" if from != "" else ("veio do UFC" if f.promo.has("ex") and w.week - int(f.promo.ex) < 60 else ("estreia na casa" if f.fights() >= 6 else "promessa"))
				join(w, f, code, why)
				(pool[div] as Array).erase(f)
	for f: Fighter in w.user_fighters():
		_court(w, f)


## Elenco acima do alvo: sai quem está pior e vem de derrota, um por mês.
static func _trim_roster(w: GameWorld, code: String, div: String, have: Array, goal: int) -> void:
	if have.size() <= goal + 2:
		return
	var worst: Fighter = null
	for f: Fighter in have:
		if f.bout_id >= 0 or w.is_user_fighter(f) or f.streak > -1 or champion(w, code, div) == f or interim(w, code, div) == f:
			continue
		if worst == null or f.rating < worst.rating:
			worst = f
	if worst != null:
		leave(w, worst, "", "dispensado")


# --- Atleta do jogador --------------------------------------------------------------------------

## Uma casa se interessa por um atleta da equipe que está livre (ou numa casa menor).
static func _court(w: GameWorld, f: Fighter) -> void:
	if w.is_president() or not f.is_pro() or f.fights() < 2 or f.streak < 1 or not _free(w, f) or not Decisions.find(w, "casa", f.id).is_empty():
		return
	if w.week - int(f.vida.get("casa_ask", -99)) < 16:
		return
	var best := ""
	var top := 0.0
	for code: String in codes():
		var sp := spec(code)
		if not (sp.alvo as Dictionary).has(f.division) or RealOrgs.roster_code(w, f) == code:
			continue
		var have := roster(w, code, f.division)
		var levels := have.map(func(x: Fighter) -> float: return float(x.level()))
		levels.sort()
		var bar := float(levels[levels.size() / 2]) if levels.size() >= 4 else 52.0
		var sc := _wants(w, f, code, sp, bar)
		if sc > 0.0:
			sc += [0.0, 14.0, 7.0, 0.0][int(sp.nivel)]
		if sc > top:
			top = sc
			best = code
	if best != "" and _roll(w, [f.id, w.week, "proposta da casa"]) < 0.6:
		_offer_user(w, f, best, false)


static func _offer_user(w: GameWorld, f: Fighter, code: String, renewal: bool) -> void:
	if not Decisions.find(w, "casa", f.id).is_empty():
		return
	f.vida["casa_ask"] = w.week
	var lvl := level_of(code)
	var n := 4 if lvl <= 2 else 3
	var org := name_of(code)
	var text := ("O contrato de %s com o %s acabou. A casa oferece mais %s." if renewal else "O %s quer %s no elenco: contrato de %s.") % ([f.short_name(), org, Fmt.plural(n, "luta", "lutas")] if renewal else [org, f.short_name(), Fmt.plural(n, "luta", "lutas")])
	if lvl == 1:
		text += " Exclusivo: o %s só pode chamar no fim dele." % Promotions.top_name()
	elif lvl == 2:
		text += " Exclusivo, com saída livre para o %s." % Promotions.top_name()
	else:
		text += " Sem exclusividade."
	if renewal:
		f.vida["casa"]["n"] = 1
	var opts := [["Assinar com o %s" % org, "Entra no ranking da casa e na fila do cinturão."], ["Ficar livre" if renewal else "Recusar", "Aceita luta em qualquer noite."]]
	Decisions.add(w, "casa", f.id, ("Renovação com o %s" if renewal else "Proposta do %s") % org, text, opts, 0 if renewal else 1, w.week + 3, {"o": code, "n": n, "re": renewal})


static func apply_choice(w: GameWorld, f: Fighter, d: Dictionary, i: int) -> String:
	if f == null:
		return ""
	var a: Dictionary = d.get("a", {})
	var code := String(a.get("o", ""))
	if bool(a.get("re", false)):
		if of(w, f) != code:
			return ""
		if i == 0:
			f.vida["casa"]["n"] = int(a.get("n", 4))
			log_move(w, code, f, "re", "renovou")
			return "%s renovou com o %s." % [f.short_name(), name_of(code)]
		leave(w, f, "", "não renovou")
		return "%s está livre no mercado." % f.short_name()
	if i != 0:
		return "%s segue onde está." % f.short_name()
	if Promotions.on_roster(w, f) or Leagues.signed(f):
		return "A proposta perdeu a validade."
	join(w, f, code, "acordo com a equipe", int(a.get("n", 4)))
	return "%s assinou com o %s." % [f.short_name(), name_of(code)]


# --- Calendário ---------------------------------------------------------------------------------

## As noites da semana. Cada casa tem o seu ritmo; o RIZIN fecha o ano em 31 de dezembro.
static func calendar(w: GameWorld, wk: int) -> void:
	var date := GameWorld.date_of(wk, 3)
	var nye := int(date.month) == 12 and int(date.day) >= 28
	for code: String in codes():
		var sp := spec(code)
		var per := float(sp.ano) / 52.0
		var phase := float(_hash(w, [code, "calendário"]) % 1000) / 1000.0
		var due := floori(wk * per + phase) > floori((wk - 1) * per + phase)
		if code == "rizin":
			due = nye or (due and not (int(date.month) == 12))
		elif Vida.holiday(wk):
			due = false
		if due:
			_night(w, wk, code, sp)


static func _night(w: GameWorld, wk: int, code: String, sp: Dictionary) -> void:
	var name := ""
	var orgs: Dictionary = RealOrgs.doc().get("orgs", {})
	for nm: String in orgs:
		if String(orgs[nm].get("elenco", orgs[nm].get("id", ""))) == code:
			name = nm
			break
	if name == "":
		return
	var spot := RealOrgs.pick_city(name, hash([w.seed, wk, name]))
	var nation := String(spot[1]) if not spot.is_empty() else String((sp.paises as Array)[0])
	var city := String(spot[0]) if not spot.is_empty() else String(((DataDB.cities(nation) as Array)[0] as Array)[0]) if not DataDB.cities(nation).is_empty() else DataDB.nation_name(nation)
	var n := Calendar._next_num(w, name, RealOrgs.number_of(name) - 1)
	Calendar._new_event(w, wk, tier_of_house(code), "%s %d" % [name, n], city, nation, int(sp.card))


## As grandes e as seis casas continentais lutam na camada de cima; as outras, na regional.
static func tier_of_house(code: String) -> int:
	return 1 if level_of(code) == 1 or RealOrgs.CONFED_BELT.has(code) else 0


# --- Card ---------------------------------------------------------------------------------------

static func _ready(w: GameWorld, f: Fighter, ev: FightEvent) -> bool:
	return f != null and f.injury.is_empty() and Matchmaker.can_fight_on(w, f, ev.week) and ev.week - f.last_fight_week >= Matchmaker.camp_gap(w, f)


## Monta as noites das casas: primeiro o cinturão, depois as lutas do ranking e do elenco. O resto
## do card fica para quem não tem contrato (Matchmaker.book_cpu).
static func book_cards(w: GameWorld) -> void:
	var events: Array = []
	for ev: FightEvent in w.events.values():
		if not ev.done and not ev.closed and ev.kind == "" and ev.tier < 2 and ev.week >= w.week + 2 and ev.week <= w.week + 8 and ev.bouts.size() < ev.slots:
			var code := RealOrgs.host_code(ev)
			if data().has(code):
				events.append([ev, code])
	events.sort_custom(func(x: Array, y: Array) -> bool: return x[0].week < y[0].week if x[0].week != y[0].week else x[0].id < y[0].id)
	var open := {} if events.is_empty() else _soltos(w)
	for it: Array in events:
		var ev: FightEvent = it[0]
		var code: String = it[1]
		var lvl := level_of(code)
		if ev.week >= w.week + 4 or ev.bouts.is_empty():
			_book_titles(w, ev, code, lvl)
		var share: float = [0.0, 0.9, 0.8, 0.6][lvl]
		var cap := mini(ev.slots - Matchmaker.house_slots(w, ev), ceili(ev.slots * share))
		if ev.bouts.size() >= cap:
			continue
		var pool: Array = roster(w, code).filter(func(f: Fighter) -> bool:
			return f.is_pro() and not w.is_user_fighter(f) and f.bout_id < 0 and not _saved_for_belt(w, code, f) and _ready(w, f, ev))
		# A promessa invicta passa na frente de quem espera há mais tempo.
		var turn := {}
		for f: Fighter in pool:
			turn[f.id] = f.last_fight_week - (int(Matchmaker.VEZ) if Matchmaker.protegida(w, f) else 0)
		pool.sort_custom(func(a: Fighter, b: Fighter) -> bool:
			return turn[a.id] < turn[b.id] if turn[a.id] != turn[b.id] else a.id < b.id)
		for f: Fighter in pool:
			if ev.bouts.size() >= cap:
				break
			if f.bout_id >= 0:
				continue
			var best := _rival_for(w, code, f, pool, ev, open)
			if best != null:
				Matchmaker.make_bout(w, ev, f, best, false, false)


## Campeão e interino só lutam valendo cinturão. Com o posto vago, os três primeiros da fila esperam a
## disputa por até meio ano.
static func _saved_for_belt(w: GameWorld, code: String, f: Fighter) -> bool:
	if level_of(code) > 2 or f.division not in divisions(w, code):
		return false
	var champ := champion(w, code, f.division)
	if champ == null:
		return w.week - f.last_fight_week < 26 and ranking(w, code, f.division).slice(0, 3).has(f.id)
	return champ == f or interim(w, code, f.division) == f


## Quem luta sem casa, por categoria: é dessa lista que sai o adversário da promessa quando o elenco não tem um na medida.
static func _soltos(w: GameWorld) -> Dictionary:
	var out := {}
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro() or f.bout_id >= 0 or int(f.record.l) == 0 or not f.injury.is_empty() or w.is_user_fighter(f) \
				or Promotions.on_roster(w, f) or Leagues.signed(f) or Rival.signed(f) or exclusive(w, f) or Reality.busy(f) or Promotions._holds_cont_belt(w, f):
			continue
		if not out.has(f.division):
			out[f.division] = []
		(out[f.division] as Array).append(f)
	return out


static func _rival_for(w: GameWorld, code: String, f: Fighter, pool: Array, ev: FightEvent = null, open := {}) -> Fighter:
	var lst := ranking(w, code, f.division)
	var mine := lst.find(f.id)
	var best: Fighter = null
	var cost := INF
	var young := Matchmaker.protegida(w, f)
	for o: Fighter in pool:
		if o == f or o.bout_id >= 0 or o.division != f.division or not Matchmaker.can_face(w, f, o):
			continue
		var gap := absf(f.rating - o.rating)
		if gap > (420.0 if young else 230.0) or absf(f.level() - o.level()) > (26.0 if young else 17.0):
			continue
		var c := Matchmaker.promessa_cost(w, f, o, gap / 14.0 + absi(mine - lst.find(o.id)) * 0.8) + Matchmaker.form_cost(f, o) - Rivalry.pull(w, f, o) - Matchmaker.style_pull(f, o)
		if c < cost:
			cost = c
			best = o
	if young and ev != null and cost > 3.0:
		var here := Promotions.circuit_of_nation(ev.nation)
		for o: Fighter in open.get(f.division, []):
			if o.bout_id >= 0 or o.level() > f.level() or not _ready(w, o, ev) or not Matchmaker.can_face(w, f, o):
				continue
			var c := Matchmaker.promessa_cost(w, f, o, 0.0) + Matchmaker.form_cost(f, o) + (1.0 if Promotions.circuit_of(o) == here else 3.5)
			if c < cost:
				cost = c
				best = o
	return best


static func _belt_booked(w: GameWorld, code: String, div: String) -> bool:
	var belt := belt_of(code)
	for b: Bout in w.bouts.values():
		if b.status == "marcada" and b.belt == belt and b.division == div:
			return true
	for o: Dictionary in w.offers:
		if String(o.get("belt", "")) == belt:
			var f := w.fighter(int(o.fighter))
			if f != null and f.division == div:
				return true
	return false


static func belts_on(w: GameWorld, ev: FightEvent) -> int:
	var n := 0
	for id: int in ev.bouts:
		var b := w.bout(id)
		if b != null and b.belt != "" and b.status != "cancelada":
			n += 1
	return n


## Disputas da noite: a categoria há mais tempo sem luta de cinturão tem a vez.
static func _book_titles(w: GameWorld, ev: FightEvent, code: String, lvl: int) -> void:
	var room := (2 if lvl == 1 or int(spec(code).ano) <= 6 else 1) - belts_on(w, ev)
	if room <= 0:
		return
	var st := book(w, code)
	var last: Dictionary = st["last"]
	var divs := divisions(w, code).duplicate()
	var empty := {}
	for div: String in divs:
		if champion(w, code, div) == null:
			empty[div] = true
	# Com vários cinturões vagos, a vitrine põe dois em jogo na mesma noite.
	if lvl >= 2 and empty.size() >= 3 and (lvl == 3 or int(spec(code).ano) > 6):
		room += 1 if empty.size() < 6 else 2
	divs.sort_custom(func(a: String, b: String) -> bool:
		if empty.has(a) != empty.has(b):
			return empty.has(a)
		var x := int(last.get(a, -200 - _hash(w, [code, a]) % 40))
		var y := int(last.get(b, -200 - _hash(w, [code, b]) % 40))
		return x < y if x != y else a < b)
	for div: String in divs:
		if room <= 0 or ev.bouts.size() >= ev.slots:
			return
		var champ := champion(w, code, div)
		var it := interim(w, code, div)
		if champ != null and it == null and ev.week - int(last.get(div, -999)) < int(TITLE_GAP[lvl]):
			continue
		if _belt_booked(w, code, div):
			continue
		var pair := _title_pair(w, ev, code, div, champ, it, lvl)
		if pair.is_empty() and champ == null and lvl > 1 and ev.week - int(last.get(div, -99)) >= 8:
			if _raise_stakes(w, ev, code, div, lvl):
				room -= 1
				continue
			pair = _with_outsider(w, ev, code, div)
		if pair.is_empty():
			continue
		_make_title(w, ev, code, pair[0], pair[1], bool(pair[2]))
		room -= 1


## [a, b, interino?] ou [].
static func _title_pair(w: GameWorld, ev: FightEvent, code: String, div: String, champ: Fighter, it: Fighter, lvl: int) -> Array:
	var queue: Array = []
	for id: int in ranking(w, code, div).slice(0, 8):
		var f := w.fighter(id)
		if f == null or not _ready(w, f, ev) or f.bout_id >= 0 or f == it:
			continue
		if w.is_user_fighter(f) and w.week - int((f.vida.get("casa", {}) as Dictionary).get("t", -99)) < 10:
			continue
		# Quem vem de derrota espera; o embalado passa na frente de uma posição.
		queue.append([queue.size() + (3.0 if f.streak < 0 else 0.0) - (1.5 if f.streak >= 3 else 0.0), f])
	queue.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1].id < b[1].id)
	if champ != null:
		if _ready(w, champ, ev) and champ.bout_id < 0:
			if it != null:
				return [champ, it, false] if _ready(w, it, ev) and it.bout_id < 0 and Matchmaker.can_face(w, champ, it, true) else []
			for q: Array in queue:
				if Matchmaker.can_face(w, champ, q[1], true):
					return [champ, q[1], false]
			return []
		var out := champ.bout_id < 0 and (int(champ.injury.get("weeks", 0)) >= OUT_WEEKS or champ.suspension >= OUT_WEEKS or Matchmaker.free_from(w, champ) > w.week + 26)
		if not out or it != null or lvl > 2:
			return []
	# Cinturão parado há meio ano: nas menores, o segundo nome pode vir de uma derrota.
	var slack := -1 if champ == null and lvl > 1 and ev.week - int((book(w, code)["last"] as Dictionary).get(div, -99)) >= 26 else 0
	for i in mini(3, queue.size()):
		for j in range(i + 1, mini(6, queue.size())):
			if queue[i][1].streak >= 0 and queue[j][1].streak >= slack and Matchmaker.can_face(w, queue[i][1], queue[j][1], true):
				if mini(queue[i][1].fights(), queue[j][1].fights()) >= (6 if lvl == 1 else (4 if lvl == 2 else 3)):
					return [queue[i][1], queue[j][1], champ != null]
	return []


## Cinturão vago e dois nomes da ponta já casados na noite: a luta deles passa a valer o cinturão.
static func _raise_stakes(w: GameWorld, ev: FightEvent, code: String, div: String, lvl: int) -> bool:
	var lst := ranking(w, code, div).slice(0, 6)
	for id: int in ev.bouts:
		var b := w.bout(id)
		if b == null or b.status != "marcada" or b.division != div or b.belt != "" or b.title or b.lg != "" or b.a not in lst or b.b not in lst:
			continue
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		if w.is_user_fighter(fa) or w.is_user_fighter(fb) or mini(fa.streak, fb.streak) < 0 or mini(fa.fights(), fb.fights()) < (4 if lvl == 2 else 3):
			continue
		_dress_title(w, ev, b, code, false)
		return true
	return false


static func _dress_title(w: GameWorld, ev: FightEvent, x: Bout, code: String, inter: bool) -> void:
	x.belt = belt_of(code)
	x.belt_interim = inter
	x.billing = 3
	x.purse_a = Matchmaker.purse(w, w.fighter(x.a), ev.tier, true)
	x.purse_b = Matchmaker.purse(w, w.fighter(x.b), ev.tier, true)
	Promotions.fit_rounds(w, x)
	Card.refresh(w, ev)


## Cinturão vago sem dois nomes prontos no elenco: a casa contrata alguém embalado da região para
## disputá-lo com o melhor que ela tem (ou dois de fora, quando ninguém dela pode lutar).
static func _with_outsider(w: GameWorld, ev: FightEvent, code: String, div: String) -> Array:
	if w.week < 4:
		return [] # as contratações começam com a carreira andando
	var lvl := level_of(code)
	var least := 5 if lvl == 2 else 3
	var home: Fighter = null
	for id: int in ranking(w, code, div):
		var f := w.fighter(id)
		if f != null and f.streak >= 0 and f.fights() >= least - 1 and f.bout_id < 0 and not w.is_user_fighter(f) and _ready(w, f, ev):
			home = f
			break
	var sp := spec(code)
	var bar := float(home.level()) if home != null else (60.0 if lvl == 2 else 53.0)
	var cands: Array = []
	for f: Fighter in w.in_division(div):
		if f.streak < 1 or f.fights() < least or not f.is_pro() or w.is_user_fighter(f) or RealOrgs.roster_code(w, f) == code or not _movable(w, f) or not _free(w, f) or not _ready(w, f, ev):
			continue
		if home != null and (absf(float(f.level() - home.level())) > 14.0 or not Matchmaker.can_face(w, home, f, true)):
			continue
		var sc := _wants(w, f, code, sp, bar)
		if sc > 0.0:
			cands.append([sc, f])
	cands.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0] if x[0] != y[0] else x[1].id < y[1].id)
	if cands.is_empty():
		return []
	var a: Fighter = home
	var b: Fighter = cands[0][1]
	if a == null:
		for row: Array in cands.slice(1, 8):
			if Matchmaker.can_face(w, row[1], b, true):
				a = row[1]
				break
		if a == null:
			return []
		join(w, a, code, "disputa de cinturão")
	join(w, b, code, "disputa de cinturão")
	return [a, b, false]


static func _make_title(w: GameWorld, ev: FightEvent, code: String, a: Fighter, b: Fighter, inter: bool) -> void:
	var mine: Fighter = a if w.is_user_fighter(a) else (b if w.is_user_fighter(b) else null)
	if mine != null and not w.is_president():
		var p := Matchmaker.purse(w, mine, ev.tier, true)
		if mine.vida.has("casa"):
			mine.vida.casa["t"] = w.week
		w.offers.append({"id": w.new_id(), "fighter": mine.id, "opp": (b if mine == a else a).id, "event": ev.id, "week": ev.week, "rounds": 5,
			"show": float(p["show"]), "win": float(p["win"]), "expires": w.week + 2, "kind": "proposta", "belt": belt_of(code), "bint": inter})
		return
	_dress_title(w, ev, Matchmaker.make_bout(w, ev, a, b, false, true), code, inter)


# --- Semana -------------------------------------------------------------------------------------

## Uma vez por save: contrato para quem já é da casa e o reinado de cada campeão, com a data e as
## defesas de verdade quando a linhagem confirma.
static func ensure(w: GameWorld) -> void:
	if not active(w) or int((w.leagues.get("houses", {}) as Dictionary).get("v", 0)) >= VERSION:
		return
	if not w.leagues.has("houses"):
		w.leagues["houses"] = {}
	w.leagues["houses"]["v"] = VERSION
	var fresh := w.week <= 1
	for f: Fighter in w.fighters.values():
		var code := String(f.vida.get("liga_real", ""))
		if code == "" or f.retired:
			continue
		if RealOrgs.roster_code(w, f) != code:
			# Já saiu da casa antes desta versão: não volta para ela ao perder o contrato novo. No
			# primeiro dia é o campeão das duas (RIZIN e PFL): a casa de origem fica anotada.
			if data().has(code) and not fresh:
				f.vida.erase("liga_real")
			continue
		if data().has(code):
			f.vida["casa"] = {"n": 1 + _hash(w, [f.id, "contrato inicial"]) % (4 if level_of(code) == 1 else 3), "s": w.week}
	# Carreira em curso: quem já tinha o cinturão continental assina com a casa dele.
	for key: String in w.cont_belts.keys():
		var parts := key.split("|")
		var code := code_of_belt(parts[0])
		var f := w.fighter(int(w.cont_belts[key]))
		if code == "" or f == null or f.retired or f.division != parts[1] or Promotions.on_roster(w, f) or Leagues.signed(f):
			w.cont_belts.erase(key)
		elif fresh and RealWorld.is_real_fighter(f) and String(f.vida.get("liga_real", "")) == "":
			# Atleta de verdade sem contrato não ganha no primeiro dia um cinturão que nunca teve.
			w.cont_belts.erase(key)
		elif RealOrgs.roster_code(w, f) == "":
			f.vida["liga_real"] = code
			f.vida["casa"] = {"n": 3, "s": w.week}
	dirty()
	_populate(w, fresh)
	for code: String in codes() + LEAGUE_OF.keys():
		var st := book(w, code)
		for div: String in divisions(w, code):
			var champ := champion(w, code, div)
			if champ != null:
				st["reign"][div] = _opening(w, code, div, champ, false, fresh)
				if st["reign"][div].has("last"):
					# A primeira cobrança de defesa só vem depois de meio ano de carreira.
					st["last"][div] = maxi(int(st["reign"][div]["last"]), w.week - int(STRIP[level_of(code)]) + 30)
			for f: Fighter in roster(w, code, div):
				if f.vida.erase("liga_real_i") and not st["int"].has(div) and f != champ:
					if champ == null:
						w.cont_belts[RealOrgs.belt_key(code, div)] = f.id
						st["reign"][div] = _opening(w, code, div, f, false, fresh)
					else:
						st["int"][div] = _opening(w, code, div, f, true, fresh)
			_fit_rank(w, code, div)


## Completa os elencos das vitrines e das casas pequenas com atletas da região (só na carreira nova)
## e sobe a meta de reposição do mundo para elas não secarem com os anos. Sorteio à parte.
static func _populate(w: GameWorld, fresh: bool) -> void:
	var state := w.rng.state
	w.rng.seed = _hash(w, ["elenco das casas"])
	# Estes atletas não são vaga à espera de uma ficha publicada: nascem com a geração completa.
	w.set_meta(&"casas", true)
	for code: String in codes():
		var sp := spec(code)
		var lvl := int(sp.nivel)
		if lvl == 1:
			continue
		var home: Array = sp.paises
		for div: String in sp.alvo:
			var have := roster(w, code, div).size()
			var need := roundi(float(sp.alvo[div]) * FILL) - have
			var key := "_pool_" + div
			if w.event_counters.has(key):
				w.event_counters[key] = int(w.event_counters[key]) + maxi(0, int(sp.alvo[div]) - have)
			if need <= 0 or not fresh:
				continue
			for _i in need:
				var nat := String(home[0]) if w.rng.randf() < 0.55 else String(home[w.rng.randi_range(0, home.size() - 1)])
				if not DataDB.fight_nations().has(nat):
					nat = String(home[0]) if DataDB.fight_nations().has(String(home[0])) else ""
				var skill := clampf(w.rng.randfn(57.0 if lvl == 2 else 52.5, 4.5), 45.0, 68.0)
				var f := FighterGenerator.make(w, div, skill, clampi(roundi(w.rng.randfn(26.0, 3.2)), 20, 35), false, nat)
				w.fighters[f.id] = f
				if w.rng.randf() >= 0.1:
					var t := WorldGenerator.team_for(w, f, w.rng)
					if t != null:
						f.team_id = t.id
						f.contract = {"cut": 0.2, "fights": w.rng.randi_range(2, 6)}
				f.vida["liga_real"] = code
				f.vida["casa"] = {"n": 1 + _hash(w, [f.id, "contrato inicial"]) % 3, "s": w.week}
	w.remove_meta(&"casas")
	w.rng.state = state
	dirty()
	if fresh:
		# O mundo do primeiro dia tem mais gente do que a meta antiga, que o esvaziava ano a ano.
		for d: Dictionary in DataDB.divisions():
			var key := "_pool_" + String(d.id)
			if w.event_counters.has(key):
				w.event_counters[key] = maxi(int(w.event_counters[key]), w.in_division(d.id).size())


static func _opening(w: GameWorld, code: String, div: String, f: Fighter, is_interim: bool, fresh: bool) -> Dictionary:
	var r := {"id": f.id, "n": f.display_name(), "na": f.nation, "s": w.week, "d": 0, "v": "", "e": ""}
	if not fresh:
		return r
	var me := _key(f.first + " " + f.last)
	for real: Dictionary in real_lineage(code, div):
		if real.has("f") or (int(real.get("i", 0)) == 1) != is_interim:
			continue
		var name := String(real.n)
		if _key(MirrorWorld.athlete(name) if MirrorWorld.is_mirror(w) else name) == me or _near(name, f):
			var defs: Array = real.get("def", [])
			r["s"] = _week_of_date(String(real.d))
			r["d"] = defs.size()
			r["v"] = String(real.get("v", ""))
			r["e"] = String(real.e)
			r["last"] = _week_of_date(String((defs.back() as Array)[1])) if not defs.is_empty() else int(r["s"])
			return r
	# Sem data publicada: o reinado começou na última luta conhecida.
	r["s"] = mini(-1, f.last_fight_week)
	return r


## Grafias diferentes do mesmo nome ("Vladislav Rudnev" e "Vladyslav Rudniev"): as três primeiras
## letras do nome e do sobrenome bastam, porque a comparação é só com o campeão da casa.
static func _near(name: String, f: Fighter) -> bool:
	var p := RealPhotos.slug(name, "").split("-", false)
	var q := RealPhotos.slug(f.first, f.last).split("-", false)
	return p.size() >= 2 and q.size() >= 2 and p[0].left(3) == q[0].left(3) and (p[1].left(4) == q[1].left(4) or p[p.size() - 1].left(4) == q[q.size() - 1].left(4))


static func week(w: GameWorld) -> void:
	if not active(w):
		return
	_sync_belts(w)
	for code: String in codes():
		var lvl := level_of(code)
		var st := book(w, code)
		for div: String in divisions(w, code):
			var champ := champion(w, code, div)
			if champ == null:
				continue
			var since := w.week - maxi(int(st["last"].get(div, -999)), int(reign_of(w, code, div).get("s", w.week)))
			var limit := int(STRIP[lvl]) - (20 if interim(w, code, div) != null else 0)
			if since > limit and champ.bout_id < 0 and not _belt_booked(w, code, div):
				_vacate(w, code, champ, "lesao" if int(champ.injury.get("weeks", 0)) >= OUT_WEEKS else "inativo")
				st["last"][div] = w.week
	for code: String in codes() + LEAGUE_OF.keys():
		for div: String in divisions(w, code):
			_fit_rank(w, code, div)
