class_name OrgWatch
extends RefCounted
## Elencos das outras organizações, os nomes de cada uma, as promessas e o aviso do assistente de quem
## pode assinar. A leitura não grava nem sorteia nada; só `week` escreve em `w.assist`:
## {"org_off": aviso desligado, "org_open": {id: semana em que ficou livre}}.

const Market := preload("res://scripts/systems/athlete_market_read.gd")
const YOUNG := 25 ## idade máxima de promessa
const PER_WEEK := 3 ## nomes por aviso


## Organização do atleta: "ufc", "one", "pfl", o código da casa, "rival" ou "" sem casa.
static func code_of(w: GameWorld, f: Fighter) -> String:
	if f == null or f.retired or not f.is_pro():
		return ""
	return "rival" if Rival.signed(f) else RealOrgs.roster_code(w, f)


static func name_of(w: GameWorld, code: String) -> String:
	if code == "rival":
		return Rival.name(w)
	if code == "ufc":
		return w.league_short()
	return Houses.name_of(code)


## A organização que o jogador preside. Empresário não tem uma.
static func own(w: GameWorld) -> String:
	return "ufc" if w.is_president() and Promotions.expanded(w) else ""


## {código: [atletas]} de todas as organizações, menos a do jogador.
static func rosters(w: GameWorld) -> Dictionary:
	var out := {}
	var mine := own(w)
	for f: Fighter in w.fighters.values():
		var code := code_of(w, f)
		if code == "" or code == mine:
			continue
		if not out.has(code):
			out[code] = []
		(out[code] as Array).append(f)
	return out


## Códigos do elenco maior para o menor.
static func codes(all: Dictionary) -> Array:
	var keys := all.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		var na := (all[a] as Array).size()
		var nb := (all[b] as Array).size()
		return na > nb if na != nb else a < b)
	return keys


static func champion(w: GameWorld, f: Fighter, code: String) -> bool:
	match code:
		"ufc":
			return int(w.champions.get(f.division, -1)) == f.id
		"one", "pfl":
			return Leagues.champion(w, "zen" if code == "one" else "vfl", f.division) == f
		"rival", "":
			return false
	return Houses.champion(w, code, f.division) == f


## Os principais: campeões primeiro, depois a nota do ranking.
static func leaders(w: GameWorld, list: Array) -> Array:
	return _sorted(list, func(f: Fighter) -> float:
		return Rankings.score(w, f) + (10000.0 if champion(w, f, code_of(w, f)) else 0.0))


## Promessas: até 25 anos, pela fase e pelos resultados que todo mundo vê. O potencial escondido não entra.
static func prospects(w: GameWorld, list: Array) -> Array:
	var young := list.filter(func(f: Fighter) -> bool: return w.age_of(f) <= YOUNG and int(f.record.w) > int(f.record.l))
	return _sorted(young, func(f: Fighter) -> float:
		return Promotions.prospect_score(w, f) + (YOUNG - w.age_of(f)) * 1.5)


static func _sorted(list: Array, rate: Callable) -> Array:
	var marks := {}
	for f: Fighter in list:
		marks[f.id] = float(rate.call(f))
	var out := list.duplicate()
	out.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		return marks[a.id] > marks[b.id] if marks[a.id] != marks[b.id] else a.id < b.id)
	return out


## "" quando o jogador já pode fazer proposta, senão o motivo.
static func block(w: GameWorld, f: Fighter) -> String:
	return Market.proposal_reason(w, f)


static func signable(w: GameWorld, list: Array) -> Array:
	return leaders(w, list.filter(func(f: Fighter) -> bool: return block(w, f) == ""))


# --- Aviso do assistente ------------------------------------------------------------------------

## O empresário precisa ter um assistente contratado. A presidência já tem secretaria.
static func has_helper(w: GameWorld) -> bool:
	return w.role != "atleta" and w.user_team() != null and (w.is_president() or not Assistant.who(w).is_empty())


static func alerts_on(w: GameWorld) -> bool:
	return not bool(w.assist.get("org_off", false))


static func set_alerts(w: GameWorld, on: bool) -> void:
	if on:
		w.assist.erase("org_off")
		# Recomeça da situação de hoje, sem despejar o mercado inteiro.
		w.assist.erase("org_open")
	else:
		w.assist["org_off"] = true


## Vale um aviso? Quem o jogador segue, campeão, nome do ranking da casa ou promessa em alta.
static func notable(w: GameWorld, f: Fighter, code: String) -> bool:
	if w.is_followed(f):
		return true
	# A nota geral corta quase todo mundo antes das contas mais caras (são mil atletas por semana).
	var young := w.age_of(f) <= YOUNG
	if f.level() < (60 if young else 66):
		return false
	if champion(w, f, code) and (code in ["ufc", "one", "pfl"] or Houses.level_of(code) <= 2):
		return true
	return Promotions.prospect_score(w, f) >= (70.0 if young else 76.0)


static func open_now(w: GameWorld) -> Dictionary:
	var out := {}
	var mine := own(w)
	for f: Fighter in w.fighters.values():
		var code := code_of(w, f)
		if f.retired or f.bout_id >= 0 or code == "" or code == mine:
			continue
		if notable(w, f, code) and block(w, f) == "":
			out[str(f.id)] = code
	return out


static func week(w: GameWorld) -> void:
	if not has_helper(w) or not alerts_on(w):
		return
	var now := open_now(w)
	var first := not w.assist.has("org_open")
	var seen: Dictionary = w.assist.get("org_open", {})
	var kept := {}
	var fresh: Array = []
	for id: String in now:
		kept[id] = int(seen.get(id, w.week))
		if not seen.has(id):
			fresh.append(w.fighter(int(id)))
	# Uma luta marcada fecha a porta por umas semanas: não avisa de novo do mesmo nome logo depois.
	for id: String in seen:
		if not kept.has(id) and w.week - int(seen[id]) < 26 and w.fighter(int(id)) != null:
			kept[id] = int(seen[id])
	w.assist["org_open"] = kept
	if first or fresh.is_empty():
		return
	fresh = leaders(w, fresh)
	var rows := PackedStringArray()
	var ids: Array = []
	for f: Fighter in fresh.slice(0, PER_WEEK):
		rows.append("%s (%s, %s, %s)" % [f.display_name(), name_of(w, code_of(w, f)), Matchmaker.division_short(f.division), f.record_text()])
		ids.append(f.id)
	var text := I18n.t("Já dá para assinar: %s.") % ", ".join(rows)
	if fresh.size() > PER_WEEK:
		text += " " + I18n.t("E mais %d em Elencos.") % (fresh.size() - PER_WEEK)
	w.add_news("market_watch", text, ids, true)
	if not w.is_president():
		Assistant.log_line(w, text, 1, "contratacoes")
