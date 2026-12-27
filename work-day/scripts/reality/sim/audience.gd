extends RefCounted
## O público: segmentos com gostos próprios, torcidas, rejeição, voto e redes sociais. Só vê o que foi ao ar.

const Defs = preload("res://scripts/reality/sim/defs.gd")

var _season: WeakRef
var s: RefCounted:
	get: return _season.get_ref()
var rng: RandomNumberGenerator
const Studio = preload("res://scripts/reality/sim/production.gd")
var segs: Array = []
var op: Array = []              # op[seg][pessoa] -1..1
var fan := PackedFloat32Array() # tamanho da torcida organizada (0..1)
var seen := PackedFloat32Array()
var pop_hist: Array = []        # por dia: [popularidade por pessoa]
var feed: Array = []            # {abs, dia, perfil, nome, txt, ev, curtidas, coments, tag, quem}
var trends: Array = []
var polls: Array = []
var ratings: Array = []         # audiência por dia (pontos)
var types: Dictionary
const PROFILES := [["fa", "@time{X}oficial"], ["fa", "@surtopela{X}"], ["hater", "@fora{X}ja"], ["humor", "@tretometro"], ["humor", "@memedaguarita"], ["noticia", "@portalespiadinha"], ["noticia", "@radarvigiados"],
	["influencer", "@duduanalisa"], ["influencer", "@nandaviu"], ["analista", "@tabelinhadojogo"], ["casual", "@tiadozap62"], ["casual", "@jantandoevendo"], ["casual", "@souporfora"], ["torcida", "@torcida{X}"]]


func setup(season: RefCounted) -> void:
	_season = weakref(season)
	rng = s.rng
	segs = Defs.db().publico["segmentos"]
	types = Defs.db().publico["tipos"]


func start() -> void:
	op.clear()
	fan.resize(s.cast.size())
	seen.resize(s.cast.size())
	for g: Dictionary in segs:
		var a := PackedFloat32Array()
		for p: RefCounted in s.cast:
			a.append(clampf((p.t("carisma") - 0.5) * 0.3 + rng.randfn(0.0, 0.07) + (rng.randf_range(-0.15, 0.25) if p.bio.has("famoso") else 0.0), -0.5, 0.5))
		op.append(a)


func airtime(ev: Dictionary) -> float:
	## Quanto um acontecimento rende na TV: força, novidade e gente conhecida.
	var v := float(ev["forca"])
	if ev.d.has("marco"): return v * (1.08 if ev.privado else 1.21)
	if ev["privado"]:
		v *= 0.9
	for q: int in ev["quem"].slice(0, 2):
		v += minf(0.12, seen[q] * 0.01)
	var t := str(ev["tipo"])
	v *= {"conversa": 0.45, "elogio": 0.5, "abraco": 0.6, "festa": 0.7, "danca": 0.6, "voto": 0.2, "beijo": 1.3, "mentira": 1.25, "promessa_quebrada": 1.35, "mentira_descoberta": 1.4, "combinou_voto": 1.1, "piada": 0.8, "louca_suja": 0.9, "noite_juntos": 1.4, "agressao": 1.6, "expulsao": 1.6, "bebida_cara": 1.4, "advertencia": 0.9}.get(t, 1.0)
	return v


func react(ev: Dictionary, reach: float) -> void:
	var tp: Array = types.get(ev["tipo"], [])
	match ev.d.get("marco", ""):
		"palco":
			tp = [{"carisma": 0.72, "humor": 0.34}, {"carisma": 0.48}]
			if ev.tipo == "rotina_publica" and ev.d.cena != "dancar":
				tp = [{"autenticidade": 0.17, "carisma": 0.07}]
		"versao":
			var open: bool = ev.d.resposta in ["confirma", "recua", "relato"]
			tp = [{"estrategia": 0.58}, {"autenticidade": 0.56 if open else -0.1, "estrategia": 0.12 if open else 0.43}]
		"reparo", "troca":
			tp = [{"autenticidade": 0.88, "carisma": 0.38}, {"autenticidade": 0.35}]
		"recaida":
			tp = [{"autenticidade": -0.74, "conflito": 0.65}, {"autenticidade": 0.21}]
	if tp.is_empty():
		return
	var who: Array = ev["quem"]
	for k in mini(2, who.size()):
		var tags: Dictionary = tp[k]
		var p := int(who[k])
		if tags.is_empty():
			continue
		var c: RefCounted = s.cast[p]
		seen[p] += reach * float(ev["forca"])
		c.st["exposicao"] += reach * float(ev["forca"]) * 10.0
		for g in segs.size():
			var pref: Dictionary = segs[g]["pref"]
			var v := 0.0
			for tg: String in tags:
				v += float(pref.get(tg, 0.0)) * float(tags[tg])
			# carisma traduz melhor; quem já é querido ganha desconto, quem é rejeitado não
			v = v * (0.75 + 0.5 * c.t("carisma")) if v > 0 else v * (1.2 - 0.4 * c.t("carisma")) * (1.0 - 0.35 * maxf(0.0, op[g][p]))
			# falso e autêntico: o público compara com o resto da edição
			if tags.has("autenticidade") and c.st["mentiras"] + c.st["promessas_quebradas"] > 3:
				v -= 0.12 * float(pref.get("autenticidade", 0.0))
			op[g][p] = clampf(op[g][p] + v * reach * float(ev["forca"]) * 0.085 * (1.0 - 0.6 * absf(op[g][p])) + rng.randfn(0.0, 0.004), -1.0, 1.0)
	# torcida: quem bate no meu favorito paga
	if who.size() >= 2 and ev["tipo"] in ["briga", "acusacao", "provocacao", "exclusao", "promessa_quebrada", "mentira_descoberta", "critica", "indicacao", "termino", "agressao", "bebida_cara"]:
		var a := int(who[0])
		var b := int(who[1])
		for g in segs.size():
			var d: float = op[g][b] - op[g][a]
			if d > 0:
				op[g][a] = clampf(op[g][a] - d * 0.07 * reach * float(ev["forca"]), -1.0, 1.0)
			else:
				op[g][b] = clampf(op[g][b] + d * 0.04 * reach * float(ev["forca"]), -1.0, 1.0)


func episode(evs: Array) -> Array:
	var l := evs.filter(func(e: Dictionary) -> bool: return not e.d.get("reservado", false))
	for e: Dictionary in l:
		e["exib"] = airtime(e) * (0.85 + rng.randf() * 0.3)
	l.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["exib"] > y["exib"])
	var out := Studio.select_episode(s, l)
	Studio.settle(s, out)
	var tot := 0.0
	for i in out.size():
		var e: Dictionary = out[i]
		var rc := 1.0 - i * 0.045
		react(e, rc)
		e["ar"] = true
		tot += float(e["exib"]) * rc
	ratings.append(snappedf(clampf(13.0 + tot * 1.15 + rng.randfn(0, 0.7), 8.0, 45.0), 0.1))
	_drift()
	_poll(out)
	if s.text_on:
		_social(out)
	return out


func _poll(aired: Array) -> void:
	var attention := {}
	for e: Dictionary in aired:
		for id: int in e["quem"].slice(0, 2):
			if id in s.inside: attention[id] = float(attention.get(id, 0.0)) + float(e["exib"])
	var ids := attention.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return attention[a] > attention[b])
	ids = ids.slice(0, 4)
	if ids.size() < 2: return
	var score := {}
	for id: int in ids:
		score[id] = exp(popularity(id) * 2.2) * (1.0 + fan[id] + float(attention[id]) * 0.23)
	polls.push_front({"dia": s.day(), "pct": _pct(score), "ev": aired[0]["id"]})
	if polls.size() > 14: polls.pop_back()


func _drift() -> void:
	for g in segs.size():
		var m := 0.0
		var a: PackedFloat32Array = op[g]
		for p in a.size():
			a[p] *= 0.992
		if segs[g]["id"] == "onda":
			for p in a.size():
				a[p] = lerpf(a[p], popularity(p) * 1.4, 0.2)
		m += 0.0
		op[g] = a
	for p in fan.size():
		if s.cast[p].in_house():
			var f := maxf(0.0, popularity(p) - 0.12) * 1.1
			fan[p] = lerpf(fan[p], clampf(f, 0.0, 1.0), 0.12)
			s.cast[p].st["seguidores"] = int(float(s.cast[p].st["seguidores"]) * (1.0 + maxf(0.0, popularity(p) + 0.25) * 0.1) + seen[p] * 160.0 * (1.0 + maxf(0.0, popularity(p))))
	var day: Array = []
	for p in fan.size():
		day.append(snappedf(popularity(p), 0.001))
	pop_hist.append(day)


func popularity(p: int) -> float:
	var x := 0.0
	for g in segs.size():
		x += op[g][p] * float(segs[g]["tam"])
	return x


func polarization(p: int) -> float:
	var m := popularity(p)
	var v := 0.0
	for g in segs.size():
		v += float(segs[g]["tam"]) * pow(op[g][p] - m, 2.0)
	return sqrt(v)


func vote_out(cands: Array) -> Dictionary:
	## Votação para eliminar. Rejeição pesa, mas torcida organizada vira voto nos adversários do seu favorito.
	var w := {}
	for c: int in cands:
		w[c] = 0.0
	for g in segs.size():
		var tot := 0.0
		var e := {}
		var up := rng.randfn(0.0, 0.12)
		for c: int in cands:
			e[c] = exp(-3.4 * (op[g][c] + rng.randfn(0.0, 0.05 + 0.08 * float(segs[g]["vol"])) + up * 0.0))
			tot += e[c]
		for c: int in cands:
			w[c] += e[c] / tot * float(segs[g]["tam"]) * float(segs[g]["eng"])
	for c: int in cands:
		var f := fan[c] * 0.55
		var best := -1
		var bv := -9.0
		for o: int in cands:      # a torcida mira em quem mais rivaliza com o favorito
			if o != c:
				var v: float = (s.cast[c].rel[o] as PackedFloat32Array)[Defs.RIVA] + (s.cast[c].rel[o] as PackedFloat32Array)[Defs.RESS] - popularity(o)
				if v > bv:
					bv = v
					best = o
		w[best] += f
	return _pct(w)


func vote_win(cands: Array) -> Dictionary:
	var w := {}
	for c: int in cands:
		w[c] = fan[c] * 0.5
	for g in segs.size():
		var tot := 0.0
		var e := {}
		for c: int in cands:
			e[c] = exp(3.6 * (op[g][c] + rng.randfn(0.0, 0.05)))
			tot += e[c]
		for c: int in cands:
			w[c] += e[c] / tot * float(segs[g]["tam"]) * float(segs[g]["eng"])
	return _pct(w)


func _pct(w: Dictionary) -> Dictionary:
	var t := 0.0
	for c: int in w:
		t += w[c]
	var out := {}
	var sum := 0.0
	var ks := w.keys()
	for i in ks.size():
		var v := snappedf(100.0 * w[ks[i]] / t, 0.01) if i < ks.size() - 1 else snappedf(100.0 - sum, 0.01)
		sum += v
		out[ks[i]] = v
	return out


func _social(aired: Array) -> void:
	var tr: RandomNumberGenerator = s.trng
	var names: Array = s.cast.map(func(p: RefCounted) -> String: return p.apelido)
	var heat := {}
	for e: Dictionary in aired:
		if e["quem"].is_empty(): continue
		var controversy := 0.0
		for q: int in e["quem"].slice(0, 2):
			controversy += polarization(q)
		var viral := float(e["exib"]) * (0.6 + controversy * 1.6) * tr.randf_range(0.5, 1.7)
		var n := clampi(int(viral * 3.0), 1, 4)
		for i in n:
			var pf: Array = PROFILES[tr.randi() % PROFILES.size()]
			var star := int(e["quem"][tr.randi() % mini(2, e["quem"].size())])
			if pf[0] in ["fa", "torcida"] and popularity(star) < -0.05: pf = PROFILES[2]
			if pf[0] == "hater" and popularity(star) > 0.15: pf = PROFILES[0]
			var handle := str(pf[1]).replace("{X}", _slug(names[star]))
			var txt := ""
			if e.tipo == "rotina_publica":
				txt = s.PublicMoments.opinion(e, pf[0], names[star], i)
			elif s.talk != null:
				txt = s.talk.post(e, {"tipo": pf[0], "nome": handle, "quem": star, "pop": popularity(star)}, names, tr)
			if txt == "":
				continue
			var likes := int(pow(10.0, minf(7.1, 1.6 + viral * 1.3 + tr.randf() * 0.9)))
			var responses := []
			if viral > 0.65:
				for j in mini(3, int(viral * 2.0)):
					var reply: Array = PROFILES[tr.randi() % PROFILES.size()]
					var handle2 := str(reply[1]).replace("{X}", _slug(names[star]))
					if handle2 == handle: continue
					var words: String = s.PublicMoments.opinion(e, reply[0], names[star], j + 1) if e.tipo == "rotina_publica" else s.talk.post(e, {"tipo": reply[0], "nome": handle2, "quem": star, "pop": popularity(star)}, names, tr)
					if words != "" and words != txt: responses.append({"nome": handle2, "txt": words})
			feed.append({"respostas": responses, "abs": maxf(float(e["abs"]), s.now - tr.randf() * 300.0), "dia": s.day(), "tipo": pf[0], "nome": handle, "txt": txt, "ev": e["id"], "quem": star, "curtidas": likes, "coments": int(likes * tr.randf_range(0.02, 0.2)), "viral": viral})
		for q: int in e["quem"].slice(0, 2):
			heat[q] = float(heat.get(q, 0.0)) + viral
	feed.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["abs"] > y["abs"])
	if feed.size() > 260:
		feed.resize(260)
	trends.clear()
	var ks := heat.keys()
	ks.sort_custom(func(x: int, y: int) -> bool: return heat[x] > heat[y])
	for q: int in ks.slice(0, 6):
		var pp := popularity(q)
		var h = ("Fica" if pp > 0.12 else ("Fora" if pp < -0.08 else "")) + names[q]
		trends.append({"tag": "#" + h, "n": int(heat[q] * 21000 + tr.randf() * 9000), "quem": q})


static func _slug(x: String) -> String:
	var a := "áàãâéêíóôõúçÁÉÍÓÚÂÊÔ"
	var b := "aaaaeeiooouCAEIOUAEO".replace("C", "c")
	x = x.to_lower()
	for i in a.length():
		x = x.replace(a[i], b[i].to_lower())
	return x


func to_dict() -> Dictionary:
	return {"op": op.map(func(a: PackedFloat32Array) -> Array: return Array(a)), "fan": Array(fan), "seen": Array(seen), "pop_hist": pop_hist, "feed": feed.slice(0, 120), "trends": trends, "ratings": ratings, "polls": polls}


func from_dict(d: Dictionary) -> void:
	op = d["op"].map(func(a: Array) -> PackedFloat32Array: return PackedFloat32Array(a))
	fan = PackedFloat32Array(d["fan"])
	seen = PackedFloat32Array(d["seen"])
	for k: String in ["pop_hist", "feed", "trends", "ratings", "polls"]:
		set(k, d[k])
