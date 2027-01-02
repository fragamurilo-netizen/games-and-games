extends RefCounted
## O roteiro da abertura da luta na transmissão com cortes (4.63). O palco segue contando a apresentação de 0 a 1, que é o
## que decide placas e poses; aqui cada trecho ganha os segundos que tem na TV, medidos pela voz do locutor desta luta: a
## frase de cada um, o cartel, o título, o nome. Quem monta as cenas é `tv_intro_3d.gd`.
const Voice := preload("res://scripts/ui/fight2d/ring_voice.gd")

## A ficha dos dois em tela cheia, antes do locutor.
const CARD := 4.4
## Até onde vai cada trecho na contagem do palco.
const UNTIL := [["azul", 0.22], ["vermelho", 0.44], ["juiz", 0.50], ["centro", 0.68], ["encarada", 0.775], ["luvas", 0.86],
	["placa", 0.94], ["sinal", 1.0]]
## Segundos na luta principal, na co-principal e no título; e no resto da noite (0: não vai ao ar).
const WHOLE := {"azul": 6.8, "vermelho": 7.2, "juiz": 2.4, "centro": 2.9, "encarada": 6.2, "luvas": 2.1, "placa": 3.0, "sinal": 3.0}
const BRIEF := {"azul": 5.2, "vermelho": 5.4, "juiz": 0.0, "centro": 2.7, "encarada": 4.0, "luvas": 2.0, "placa": 1.1, "sinal": 2.7}


## O que o locutor diz, quando diz, e o que a câmera mostra enquanto isso:
## {spans: {trecho: segundos}, host: segundos do locutor no centro, shout: quando ele grita,
## say: [[segundo, [falas], o que é, de quem]], shots: {trecho: [[segundo, plano]]}}. Os segundos de `say` contam do fim
## da ficha.
static func write(st: FightStage2D, full: bool) -> Dictionary:
	var spans: Dictionary = (WHOLE if full else BRIEF).duplicate()
	var out := {"spans": spans, "say": [], "shots": {}}
	var bout: Dictionary = st.bout_info
	var title := bool(bout.get("title", false)) or String(st.bug.get("title", "")).contains("CINTURÃO")
	var rounds := int(bout.get("rounds", st.bug.get("rounds", 3)))
	var open: Array = ["a_rounds%d" % rounds]
	if full:
		open.push_front("a_coprincipal" if String(bout.get("slot", "")) == "Co-principal" else "a_principal")
	var shout: Array = ["a_cinturao"] if title else [Voice.CALLS[posmod(st.program.mood, 3)]]
	var t := 0.45
	out.say.append([t, open, "rounds", -1])
	t += maxf(1.2, Voice.length(open)) + 0.30
	out.shout = t
	out.say.append([t, shout, "grito", -1])
	t += maxf(1.2, Voice.length(shout)) + 0.35
	out.shots.locutor = [[0.0, "mestre"], [float(out.shout) - 0.15, "grito"], [t, "casa"]]
	out.host = t + (1.6 if full else 1.1)
	var base := float(out.host)
	for i: int in [1, 0]:
		var name := "azul" if i == 1 else "vermelho"
		var info: Dictionary = st._info[i]
		var f: Fighter = st._fgt[i]
		t = 0.30
		var shots := [[0.0, "rosto"]]
		var call: Array = ["a_" + name] if full else [name]
		out.say.append([base + t, call, "canto", i])
		t += maxf(1.2, Voice.length(call)) + 0.30
		if full:
			var tale := record_of(f)
			if not tale.is_empty():
				shots.append([t - 0.10, "corpo"])
				out.say.append([base + t, tale, "", i])
				t += Voice.length(tale) + 0.25
		var rank: Array = []
		if bool(info.get("champ", false)):
			rank = ["a_campeao"]
			if full:
				shots.append([t - 0.10, "cinta"])
		elif int(f.record.l) == 0 and int(f.record.w) >= 5:
			rank = ["a_invicto"]
		if not rank.is_empty() and Voice.length(rank) > 0.0:
			out.say.append([base + t, rank, "", i])
			t += Voice.length(rank) + 0.20
		var who := Voice.name_of(f.first, f.last)
		t = maxf(t, 2.0)
		shots.append([t, "nome"])
		out.say.append([base + t + 0.25, who, "nome", i])
		t += maxf(1.35, Voice.length(who) + 0.45)
		shots.append([t, "gesto"])
		out.shots[name] = shots
		t += (2.7 if full else 1.9) + (0.5 if bool(info.get("champ", false)) else 0.0)
		spans[name] = t
		base += t
	return out


## "With a professional record of twenty-one wins, ten losses and one draw." Só quando o cartel está gravado.
static func record_of(f: Fighter) -> Array:
	var won := int(f.record.w)
	var lost := int(f.record.l)
	var parts: Array = ["a_cartel", "v%d" % won, "d%d" % lost]
	if int(f.record.d) > 0:
		parts.append("e%d" % int(f.record.d))
	for key: String in parts:
		if not Voice.has(key):
			return []
	return parts if won + lost > 0 else []


## O andamento depois de `dt` segundos. Trecho que não vai ao ar é pulado.
static func advance(p: float, dt: float, spans: Dictionary) -> float:
	var from := 0.0
	for e: Array in UNTIL:
		var to := float(e[1])
		if p < to - 0.000001:
			var span := float(spans[e[0]])
			if span > 0.0:
				var rate := (to - from) / span
				if dt * rate < to - p:
					return p + dt * rate
				dt -= (to - p) / rate
			p = to
		from = to
	return p


## Em que trecho está: {name, t, span, since}. `since` conta desde o fim do locutor.
static func where(p: float, spans: Dictionary) -> Dictionary:
	var from := 0.0
	var since := 0.0
	for e: Array in UNTIL:
		var to := float(e[1])
		var span := float(spans[e[0]])
		if p < to - 0.000001 and span > 0.0 or e == UNTIL[-1]:
			var t := clampf((p - from) / (to - from), 0.0, 1.0) * span
			return {"name": e[0], "t": t, "span": span, "since": since + t}
		since += span
		from = to
	return {}


## Quantos segundos a apresentação inteira dura, com a ficha e o locutor.
static func total(script: Dictionary) -> float:
	var sum := CARD + float(script.host)
	for e: Array in UNTIL:
		sum += float(script.spans[e[0]])
	return sum
