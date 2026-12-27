extends RefCounted
## Memória do circuito. O vídeo exige os atletas completos. Para estudar
## os últimos rivais basta guardar os totais da súmula, sem o filme.
const KEYS := ["thrown","landed","jabs","body_thrown","counters","kd","clean"]
const HALL := 120


static func digest(outcome: Dictionary) -> Array:
	var stats := []
	for side: Dictionary in outcome.get("stats",[]):
		for k: String in KEYS:
			stats.append(int(side.get(k,0)))
	return stats if stats.size() == 2 * KEYS.size() else []


static func valid(d: Dictionary) -> bool:
	var past: Variant = d.get("legacy",[])
	if not past is Array or past.size() > HALL:
		return false
	for item in past:
		if not item is Dictionary or not item.get("name") is String or not item.get("next") is String:
			return false
		for key in ["div","id","start","end","defenses"]:
			if not item.get(key) is int or item[key] < 0:
				return false
		if item.div >= d.ladder.size() or item.end < item.start or item.end > d.week:
			return false
	return true


static func reign(l, d: int, now: int, next := "") -> Dictionary:
	var f: Fighter = l.w.fighter(l.crowns[d])
	return {"id":f.id, "name":f.display_name(), "div":d, "start":l.reigns[d].since,
		"end":now, "defenses":l.reigns[d].defenses, "next":next}


static func remember(l, d: int, now: int, winner: int) -> void:
	l.legacy.push_front(reign(l,d,now,l.w.fighter(winner).display_name()))
	if l.legacy.size() > HALL:
		l.legacy.pop_back()


static func hall(l) -> Array:
	var list: Array = l.legacy.duplicate()
	for d in l.ladder.size():
		list.append(reign(l,d,l.w.week))
	list.sort_custom(func(a: Dictionary,b: Dictionary):
		if a.defenses != b.defenses:
			return a.defenses > b.defenses
		var first := int(a.end - a.start)
		var second := int(b.end - b.start)
		return first > second if first != second else a.id < b.id)
	return list


## Ranking de desempenho, separado por sexo. O rating já leva em conta
## o nível do rival. Os pontos de título representam o reinado vigente.
static func leaders(l, female: bool) -> Array:
	var list := []
	for d in l.ladder.size():
		if (l.DIVISIONS[d][3] == 10) != female:
			continue
		for id: int in l.ladder[d]:
			var f: Fighter = l.w.fighter(id)
			var champion: bool = l.crowns[d] == id
			var bonus := 58 + 22 * mini(6,int(l.reigns[d].defenses)) if champion else 0
			var run := 13 * clampi(f.streak,-4,5)
			# Um cartel invicto curto pesa menos do que anos vencendo.
			# O termo é limitado para que vitórias fáceis não comprem o topo.
			var w := float(f.record.w)
			var lds := float(f.record.l) + float(f.record.d) * 0.5
			var record := roundi(68.0 * (w - lds) / (8.0 + w + lds))
			var start := int(f.look.get("bx_since",0))
			var elapsed := maxi(0, int(l.w.week) - maxi(start,f.last_fight_week) - 32)
			var penalty := mini(240, elapsed * 3)
			list.append({"id":id,"div":d,"title":champion,"rating":roundi(f.rating),
				"score":roundi(f.rating)+bonus+run+record-penalty,"record":record,"bonus":bonus,"run":run,"penalty":penalty})
	list.sort_custom(func(x: Dictionary,y: Dictionary):
		return x.score > y.score if x.score != y.score else x.id < y.id)
	return list


static func measure(l, id: int) -> Dictionary:
	var own := {}
	var others := {}
	for key in KEYS:
		own[key] = 0
		others[key] = 0
	var n := 0
	for item: Dictionary in l.recent(l.div_of(id),id,5):
		if item.get("metrics",[]).is_empty():
			continue
		var side := int(item.b == id)
		for k in KEYS.size():
			own[KEYS[k]] += item.metrics[side * KEYS.size() + k]
			others[KEYS[k]] += item.metrics[(1-side) * KEYS.size() + k]
		n += 1
	if not n or own.thrown <= 0:
		return {}
	return {"n":n,"jab":roundi(100.0*own.jabs/own.thrown), "low":roundi(100.0*own.body_thrown/own.thrown),
		"counter":roundi(100.0*own.counters/maxi(1,own.landed)), "acc":roundi(100.0*own.landed/own.thrown),
		"allowed":roundi(100.0*others.landed/maxi(1,others.thrown)), "kd":own.kd, "fell":others.kd}


static func prepare(intel: Dictionary, form: Dictionary) -> void:
	if form.is_empty() or form.n < 2:
		return
	if form.low >= 29:
		intel.plan = "contra"
		intel.drill = "counter"
		intel.reason = I18n.t("O histórico mostra muitos ataques ao tronco. Feche o cotovelo e responda por cima.")
	elif form.counter >= 27:
		intel.plan = "distancia"
		intel.drill = "jab"
		intel.reason = I18n.t("O rival pontua nas respostas. Use a mão da frente e saia da linha.")
	elif form.jab >= 42 and intel.gap < 3:
		intel.plan = "pressao"
		intel.drill = "inside"
		intel.reason = I18n.t("O jab domina a entrada do rival. Encurte com a guarda alta, cortando a saída lateral.")
