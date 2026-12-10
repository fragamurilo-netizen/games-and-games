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
static func blocks(ev: FightEvent) -> Array:
	var h := main_hour(ev)
	var out: Array = []
	if ev.tier >= 2 and ev.ppv:
		out.append({"k": "early", "name": "Preliminares iniciais", "hour": h - 4})
	out.append({"k": "prelim", "name": "Preliminares", "hour": h - 2})
	out.append({"k": "main", "name": "Card principal", "hour": h})
	return out


## Hora local (0-23) de um bloco ("early", "prelim" ou "main").
static func block_hour(ev: FightEvent, k: String) -> int:
	for b: Dictionary in blocks(ev):
		if String(b["k"]) == k:
			return posmod(int(b["hour"]), 24)
	return main_hour(ev)


## "Preliminares 20h · Card principal 22h" (hora local da sede).
static func schedule_line(ev: FightEvent) -> String:
	var parts: PackedStringArray = []
	for b: Dictionary in blocks(ev):
		if String(b["k"]) == "early":
			continue
		parts.append("%s %dh" % [I18n.t(String(b["name"])), posmod(int(b["hour"]), 24)])
	return " · ".join(parts)


## Semana da luta, na ordem da vida real: coletiva na quinta, pesagem conforme a regra da casa
## (véspera ou mesmo dia) e a noite no sábado.
static func week_line(w: GameWorld, ev: FightEvent) -> String:
	var weigh := String(Promotions.rules(w, ev).get("weigh", "vespera"))
	var wl := "Pesagem no sábado de manhã" if weigh == "mesmo_dia" else "Pesagem na sexta, 9h"
	return "%s · %s" % [I18n.t("Coletiva na quinta"), I18n.t(wl)]


## Rótulo do tipo de noite para o cartaz: "Pay-per-view", "Fight Night", "Contender Series"...
static func night_kind(w: GameWorld, ev: FightEvent) -> String:
	var k := Promotions.org_key(w, ev)
	if k == "dwcs":
		return "Contender Series"
	if k == "rival":
		return "Liga rival"
	if k == "reality":
		return "Reality"
	if ev.tier >= 2:
		return "Pay-per-view" if ev.ppv else "Fight Night"
	if ev.tier == 1:
		return "Circuito continental"
	return "Evento regional"
