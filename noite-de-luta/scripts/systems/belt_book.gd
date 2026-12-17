class_name BeltBook
extends RefCounted
## Os cinturões na ficha (3.31): de qual categoria era cada luta de cinturão e o que o atleta tem.
##
## Antes, o histórico marcava só "Cinturão" e a ficha dizia "Cinturões: 1 (6 defesas)". Quem viu
## Volkanovski campeão e, no histórico, a derrota para Makhachev numa luta de cinturão não tinha
## como saber que aquela era a dos leves, uma categoria acima. Agora cada luta diz a categoria
## (`div` no histórico: a luta do jogo grava a do combate, a real vem do UFCStats) e o tipo
## (cinturão, interino, BMF, final de torneio), e a ficha junta tudo por categoria.


## A categoria da luta: a gravada no histórico, a do combate do jogo, ou "".
static func div_of(w: GameWorld, hst: Dictionary) -> String:
	var d := String(hst.get("div", ""))
	if d != "":
		return d
	var b := w.bout(int(hst.get("bout", -1))) if w != null else null
	return b.division if b != null else ""


## A etiqueta da linha do histórico ("" quando a luta não valia nada além da vitória).
static func tag(w: GameWorld, hst: Dictionary) -> String:
	if bool(hst.get("bmf", false)):
		return "Cinturão BMF"
	if bool(hst.get("final", false)):
		return "Final do TUF" if String(hst.get("event", "")).contains("Ultimate Fighter") else "Final do torneio"
	var title := bool(hst.get("title", false))
	var interim := bool(hst.get("interim", false))
	if not title and not interim:
		return ""
	var div := div_of(w, hst)
	var base := "Cinturão interino" if interim else "Cinturão"
	return base if div == "" else "%s %s" % [base, Matchmaker.division_name(div)]


## As lutas de cinturão de toda a carreira (as de antes do jogo e as do jogo), da mais velha para a
## mais nova.
static func belt_fights(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	for h: Dictionary in PastFights.of(w, f) + f.history:
		if bool(h.get("title", false)) or bool(h.get("interim", false)) or bool(h.get("bmf", false)):
			out.append(h)
	return out


## O resumo da ficha: uma linha por cinturão (categoria, interino, BMF), com o que ele tem hoje
## primeiro. Cada item: {"text", "detail", "gold"}.
static func summary(w: GameWorld, f: Fighter) -> Array:
	var groups := {}
	var order: Array = []
	for h: Dictionary in belt_fights(w, f):
		var div := div_of(w, h)
		var key := "bmf" if bool(h.get("bmf", false)) else ("int:" if bool(h.get("interim", false)) else "") + (div if div != "" else f.division)
		if not groups.has(key):
			groups[key] = {"w": 0, "l": 0, "y0": 9999, "y1": 0}
			order.append(key)
		var g: Dictionary = groups[key]
		var res := String(h.get("res", ""))
		if res == "V":
			g["w"] = int(g["w"]) + 1
		elif res == "D":
			g["l"] = int(g["l"]) + 1
		var y := int(GameWorld.date_of(int(h.get("week", 0)))["year"])
		g["y0"] = mini(int(g["y0"]), y)
		g["y1"] = maxi(int(g["y1"]), y)
	var fem := f.is_female()
	var out: Array = []
	# O que ele tem hoje, mesmo sem luta registrada (campeão de fábrica de um mundo novo).
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		if int(w.champions.get(div, -1)) == f.id:
			var since := _since(w, div, f)
			var line := "%s %s" % ["Campeã" if fem else "Campeão", Matchmaker.division_name(div)]
			var detail := ("desde %d · " % since if since > 0 else "") + Fmt.plural(_defenses(w, f, div), "defesa", "defesas")
			if div != f.division:
				detail += " · ganhou numa superluta, luta nos %s" % Matchmaker.division_name(f.division, true)
			out.append({"text": line, "detail": detail, "gold": true})
			groups.erase(div)
		elif int(w.interim.get(div, -1)) == f.id:
			out.append({"text": "%s interin%s %s" % ["Campeã" if fem else "Campeão", "a" if fem else "o", Matchmaker.division_name(div)], "detail": "a próxima luta é a unificação", "gold": true})
			groups.erase("int:" + div)
	if Bmf.holder(w) == f:
		var gb: Dictionary = groups.get("bmf", {"w": 0, "l": 0})
		out.append({"text": "%s do cinturão BMF" % ("Dona" if fem else "Dono"), "detail": "título simbólico do lutador mais casca-grossa · " + _wl(gb), "gold": true})
		groups.erase("bmf")
	for key: String in order:
		if not groups.has(key):
			continue
		var g2: Dictionary = groups[key]
		var years := str(g2["y0"]) if int(g2["y0"]) == int(g2["y1"]) else "%d a %d" % [g2["y0"], g2["y1"]]
		var ex := "Ex-campeã" if fem else "Ex-campeão"
		var text := ""
		if key == "bmf":
			text = ("Ex-dona do cinturão BMF" if fem else "Ex-dono do cinturão BMF") if int(g2["w"]) > 0 else "Disputou o cinturão BMF"
		elif key.begins_with("int:"):
			var dn := Matchmaker.division_name(key.substr(4))
			text = ("%s interin%s %s" % [ex, "a" if fem else "o", dn]) if int(g2["w"]) > 0 else "Disputou o cinturão interino %s" % dn
		else:
			text = ("%s %s" % [ex, Matchmaker.division_name(key)]) if int(g2["w"]) > 0 else "Disputou o cinturão %s" % Matchmaker.division_name(key)
		out.append({"text": text, "detail": "%s · %s" % [years, _wl(g2)], "gold": false})
	return out


static func _wl(g: Dictionary) -> String:
	var parts: Array = []
	if int(g.get("w", 0)) > 0:
		parts.append(Fmt.plural(int(g["w"]), "vitória", "vitórias"))
	if int(g.get("l", 0)) > 0:
		parts.append(Fmt.plural(int(g["l"]), "derrota", "derrotas"))
	return " e ".join(parts) + (" em lutas que valiam o título" if not parts.is_empty() else "sem luta pelo título ainda")


## Desde quando é campeão da categoria (o ano), pelo registro de campeões ou pela luta que ganhou.
static func _since(w: GameWorld, div: String, f: Fighter) -> int:
	var hist: Array = w.title_history.get(div, [])
	for i in range(hist.size() - 1, -1, -1):
		var h: Dictionary = hist[i]
		if int(h.get("id", -1)) == f.id and not String(h.get("how", "")).begins_with("interino,"):
			return int(GameWorld.date_of(int(h.get("week", 0)))["year"])
	var wins: Array = belt_fights(w, f).filter(func(h: Dictionary) -> bool: return String(h.get("res", "")) == "V" and bool(h.get("title", false)) and div_of(w, h) in [div, ""])
	if wins.is_empty():
		return 0
	# A conquista é a primeira vitória depois da última derrota numa luta de cinturão da categoria.
	var start: Dictionary = wins[0]
	for h: Dictionary in belt_fights(w, f):
		if div_of(w, h) not in [div, ""] or not bool(h.get("title", false)):
			continue
		if String(h.get("res", "")) == "D":
			start = {}
		elif start.is_empty():
			start = h
	return int(GameWorld.date_of(int(start.get("week", wins[0]["week"])))["year"])


## Defesas do reinado de agora (vitórias de cinturão na categoria depois da conquista).
static func _defenses(w: GameWorld, f: Fighter, div: String) -> int:
	var fights: Array = belt_fights(w, f).filter(func(h: Dictionary) -> bool: return bool(h.get("title", false)) and div_of(w, h) == div)
	if fights.is_empty():
		return f.title_defenses if div == f.division else 0
	var n := -1
	for h: Dictionary in fights:
		n = n + 1 if String(h.get("res", "")) == "V" else -1
	return maxi(0, n)
