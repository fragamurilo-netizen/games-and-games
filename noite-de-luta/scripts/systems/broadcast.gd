class_name Broadcast
extends RefCounted
## Grade da transmissão de uma noite, como as organizações grandes fazem (1.24.0): o card dividido
## em blocos com horário local. Nas Américas o card principal entra às 22h; na Europa, África e
## Oriente Médio, às 21h (no horário nobre de lá e ainda à tarde nas Américas); na Ásia e na
## Oceania, de manhã cedo, para pegar o horário nobre americano. Eventos numerados têm as
## preliminares iniciais; Fight Nights e circuitos, só preliminares e card principal. Nada aqui
## consome RNG nem vai para o save.

## Hora local do card principal por confederação da sede (numerado, Fight Night).
const MAIN_HOUR := {"CONMEBOL": 22, "CONCACAF": 22, "UEFA": 21, "CAF": 21, "AFC": 21, "OFC": 12}
## Sedes da AFC no leste da Ásia (mesma lógica da Oceania: card de manhã).
const EAST := ["JPN", "KOR", "CHN", "PHL", "SGP", "THA", "MNG", "TWN", "HKG", "IDN", "VNM", "MYS"]


## Hora local (0-23) em que o card principal entra no ar.
static func main_hour(ev: FightEvent) -> int:
	var confed := String(DataDB.nation(ev.nation).get("confed", "CONMEBOL"))
	if confed == "AFC" and ev.nation in EAST:
		return 11
	var h := int(MAIN_HOUR.get(confed, 22))
	# Noite menor começa mais cedo.
	if ev.tier <= 0:
		h -= 2
	elif ev.tier == 1:
		h -= 1
	return h


## Os blocos da noite, do primeiro ao último: [{"k": "early"|"prelim"|"main", "name", "hour"}].
static func blocks(ev: FightEvent, w: GameWorld = null) -> Array:
	# O Contender Series é um bloco só: cinco lutas, às 17h de Las Vegas (20h no leste).
	if ev.kind == "dwcs":
		return [{"k": "main", "name": "Cinco lutas", "hour": 17}]
	var h := main_hour(ev)
	var pre := h - 2
	var early := ev.tier >= 2 and ev.ppv
	if announced(w, ev):
		var row: Array = Calendar.UFC_OPENING[ev.week]
		pre = int(row[3])
		h = int(row[4])
		early = bool(row[5])
	var out: Array = []
	if early:
		out.append({"k": "early", "name": "Preliminares iniciais", "hour": h - 4})
	out.append({"k": "prelim", "name": "Preliminares", "hour": pre})
	out.append({"k": "main", "name": "Card principal", "hour": h})
	return out


## Hora local (0-23) de um bloco ("early", "prelim" ou "main").
static func block_hour(ev: FightEvent, k: String, w: GameWorld = null) -> int:
	for b: Dictionary in blocks(ev, w):
		if String(b["k"]) == k:
			return posmod(int(b["hour"]), 24)
	return main_hour(ev)


## Se o presidente transferiu o evento, a grade volta a ser estimada.
static func announced(w: GameWorld, ev: FightEvent) -> bool:
	if w == null or not Calendar.ufc_calendar(w) or ev.tier != 2 or not Calendar.UFC_OPENING.has(ev.week):
		return false
	var row: Array = Calendar.UFC_OPENING[ev.week]
	return row[0] == ev.city and row[1] == ev.nation and row[2] == ev.ppv


static func time_zone(w: GameWorld, ev: FightEvent) -> String:
	return "Brasília" if announced(w, ev) else I18n.t("hora local")


## "Preliminares 20h · Card principal 22h" (hora local da sede).
static func schedule_line(ev: FightEvent, w: GameWorld = null) -> String:
	var parts: PackedStringArray = []
	var ufc := w != null and Promotions.org_key(w, ev) == "ufc"
	for b: Dictionary in blocks(ev, w):
		if ufc:
			if b.k == "early" and Card.bouts(w, ev).size() <= Card.main_card_size(ev) + 4:
				continue
			var label := String({"early": "Iniciais", "prelim": "Preliminares", "main": "Principal"}[b.k])
			parts.append("%s %dh" % [I18n.t(label), int(b.hour)])
			continue
		if String(b["k"]) == "early":
			continue
		parts.append("%s %dh" % [I18n.t(String(b["name"])), posmod(int(b["hour"]), 24)])
	return " · ".join(parts)


## Semana da luta, na ordem da vida real: coletiva na quinta, pesagem conforme a regra da casa
## (véspera ou mesmo dia) e a noite no sábado.
static func week_line(w: GameWorld, ev: FightEvent) -> String:
	if ev.kind == "dwcs":
		return I18n.t("Pesagem na segunda, 9h")
	var weigh := String(Promotions.rules(w, ev).get("weigh", "vespera"))
	var wl := "Pesagem no sábado de manhã" if weigh == "mesmo_dia" else "Pesagem na sexta, 9h"
	return "%s · %s" % [I18n.t("Coletiva na quinta"), I18n.t(wl)]


## Rótulo do tipo de noite para o cartaz: "Pay-per-view", "Fight Night", "Contender Series"...
static func night_kind(w: GameWorld, ev: FightEvent) -> String:
	var k := Promotions.org_key(w, ev)
	if k == "dwcs":
		return "VANTA Prospect Series" if MirrorWorld.is_mirror(w) else "Contender Series"
	if k == "rival":
		return "Liga rival"
	if k == "reality":
		return "Reality"
	if k == "ufc" and not ev.ppv and MirrorWorld.is_mirror(w):
		return "Nightfall"
	if k == "ufc" and ev.ppv:
		return "Evento numerado"
	if ev.tier >= 2:
		return "Pay-per-view" if ev.ppv else "Fight Night"
	if ev.tier == 1:
		return "Circuito continental"
	return "Evento regional"
