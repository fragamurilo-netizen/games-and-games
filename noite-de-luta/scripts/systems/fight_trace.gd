extends RefCounted
## Diagnóstico opcional. Captura os pesos já avaliados, antes da resolução.
## Não acessa os cartões, os sorteios nem os atributos privados do oponente.
var pending := [{}, {}]
var sequence := [{}, {}]
var profiles := ["", ""]


func _init(fighters: Array) -> void:
	for i in mini(2, fighters.size()):
		profiles[i] = Archetype.name_of(Archetype.of(fighters[i]))


func context(e: FightEngine, i: int) -> Dictionary:
	var limits: Array[String] = []
	if e.s[i].st < 0.30 or e.s[i].winded > 0.3:
		limits.append("Fôlego baixo")
	if e.s[i].legs > 0.55 or e._unstable[i] > 0.3:
		limits.append("Apoio comprometido")
	if e._grip_load[i] > 0.6:
		limits.append("Pegada fatigada")
	if e.cage and (e.tie_owner != i if e.pos == "clinch" else e._edge(i,e.space) < 0.0):
		limits.append("Recuo limitado pela grade")
	if not e.rules.get("elbows",true):
		limits.append("Cotoveladas proibidas")
	var signals: Vector4 = e._signals[i]
	var observations := {"feint": signals.x, "pivot": signals.y, "fence": signals.z,
		"failed_rise": signals.w, "guard": e.s[i].guard_zone, "line": e.s[i].guard_read,
		"balance": e.corner_balance[i], "sequence": e.anticipated_sequence(1-i)}
	return {"profile": profiles[i], "observed": observations, "limits": limits,
		"plan": [e.plans[i].distancia, e.plans[i].postura, e.plans[i].jogo], "phase": e.pos, "range": e.dist, "stamina": e.s[i].st, "stance": e._stance(i)}


func select_action(e: FightEngine, i: int, keys: Array, weights: Array, chosen: String, reason: String) -> void:
	var best: Array = []
	var total := 0.0
	var selected := 0.0
	for n in keys.size():
		var value := float(weights[n])
		if value <= 0.0:
			continue
		total += value
		if keys[n] == chosen:
			selected = value
		if best.size() == 3 and value <= float(best[-1].score):
			continue
		var rank := 0
		while rank < best.size() and float(best[rank].score) >= value:
			rank += 1
		best.insert(rank, {"action": keys[n], "score": value})
		if best.size() > 3:
			best.pop_back()
	for option: Dictionary in best:
		option.score = snappedf(option.score / total, 0.0001)
	var info := context(e, i)
	info["opponent"] = context(e, 1-i)
	info["options"] = best
	info["chosen"] = chosen
	info["weight"] = snappedf(selected / maxf(total, 0.000001), 0.0001)
	info["reason"] = reason
	pending[i] = info


func mark(e: FightEngine, i: int, weights: Dictionary, choice: String, reason: String) -> void:
	select_action(e, i, weights.keys(), weights.values(), choice, reason)


func record(e: FightEngine, i: int, type: String, data: Dictionary) -> void:
	if i < 0 or type not in ["golpe","gnp","queda","puxa_guarda","fin","finta","clinch","solta","passa","levanta","raspa","disputa","repoe","mat_return"]:
		return
	var action := String(data.get("k",data.get("gk",data.get("td",data.get("sub",data.get("attempt",type))))))
	var snap: Dictionary = pending[i]
	if type == "golpe" and e._combo_school and e._combo_i >= 0 and not data.get("ctr",false) and not sequence[i].is_empty():
		snap = sequence[i].duplicate(true)
		snap["step"] = e._combo_i
	elif snap.is_empty() or action != snap.chosen:
		# Uma saída obrigatória não compara opções fictícias.
		snap = context(e, i)
		snap["opponent"] = context(e, 1-i)
		snap["options"] = []
		snap["chosen"] = action
		snap["reason"] = "Resposta imediata" if data.get("ctr",false) else "Continuação da ação"
	pending[i] = {}
	snap["action"] = action
	snap["outcome"] = String(data.get("def",data.get("impact_kind",e.pos)))
	if data.has("ok"):
		snap.outcome = "sucesso" if data.ok else "defesa"
	elif data.has("lock"):
		snap.outcome = "encaixe" if data.lock else "defesa"
	elif type == "disputa":
		snap.outcome = "parcial" if data.partial else "defesa"
	if type == "golpe" and e.pos == "solto" and not data.get("direct",false):
		snap["reach_m"] = e._window_m.x
		snap["target_m"] = e._window_m.y
		snap["arrival_s"] = e._window_m.z
		if e._window_m.x < e._window_m.y:
			snap.limits.append("Alvo fora do alcance no contato")
	data["read"] = snap
