class_name Decisions
extends RefCounted
## Decisões com prazo: o que acontece com a equipe do jogador e pede uma escolha dele (tratamento
## de lesão, protocolo de concussão, caso de antidoping, troca de categoria, briga na comissão
## técnica, proposta de contrato de organização). Cada decisão tem duas a quatro opções, cada uma
## com o que acontece se for escolhida, uma opção padrão e um prazo. Passou do prazo sem resposta,
## vale a padrão (é o que a equipe faria sozinha).
##
## Mora em `GameWorld.decisions`: [{id, k, f, t, x, o: [[rótulo, consequência], ...], d, due, a, wk}]
## - k: o tipo (quem aplica a escolha, ver `_apply`);
## - f: o lutador (-1 quando é da academia);
## - t/x: título e texto, em português (traduzidos na tela pelos moldes);
## - d: índice da opção padrão; due: última semana para responder; a: dados do tipo.
## A numeração é própria (`decision_seq`): não gasta `new_id` nem o sorteio do mundo.

## Quantas decisões abertas no máximo (as mais velhas saem pela padrão).
const MAX_OPEN := 12


static func add(w: GameWorld, kind: String, fid: int, title: String, text: String, opts: Array, default_i: int, due: int, data: Dictionary = {}) -> Dictionary:
	# Uma decisão do mesmo tipo para o mesmo lutador de cada vez: a nova substitui a velha.
	var old := find(w, kind, fid)
	if not old.is_empty():
		w.decisions.erase(old)
	w.decision_seq += 1
	var d := {"id": w.decision_seq, "k": kind, "f": fid, "t": title, "x": text, "o": opts, "d": clampi(default_i, 0, maxi(0, opts.size() - 1)),
		"due": maxi(due, w.week), "a": data, "wk": w.week}
	w.decisions.append(d)
	while w.decisions.size() > MAX_OPEN:
		resolve(w, int((w.decisions[0] as Dictionary)["id"]), -1)
	return d


static func find(w: GameWorld, kind: String, fid: int) -> Dictionary:
	for d: Dictionary in w.decisions:
		if String(d["k"]) == kind and int(d["f"]) == fid:
			return d
	return {}


static func by_id(w: GameWorld, id: int) -> Dictionary:
	for d: Dictionary in w.decisions:
		if int(d["id"]) == id:
			return d
	return {}


static func of_fighter(w: GameWorld, fid: int) -> Array:
	return w.decisions.filter(func(d: Dictionary) -> bool: return int(d["f"]) == fid)


## Quem manda a decisão (o remetente na caixa de entrada).
static func sender(w: GameWorld, d: Dictionary) -> String:
	match String(d["k"]):
		"trat", "conc":
			return "Departamento médico"
		"dope":
			return "Comissão antidoping"
		"div":
			return "Nutricionista"
		"crew":
			return "Comissão técnica"
		"promo":
			return String((d.get("a", {}) as Dictionary).get("org_name", "Organização"))
		"vida":
			return "Assessoria"
		"crise":
			return "Assessoria de imprensa"
		"pedido":
			var who := w.fighter(int(d["f"]))
			return who.display_name() if who != null else "Atleta"
		"liga":
			return Leagues.name_of(String((d.get("a", {}) as Dictionary).get("o", "vfl")))
		"casa":
			return Houses.name_of(String((d.get("a", {}) as Dictionary).get("o", "")))
	return "Academia"


## Rótulo da opção padrão.
static func default_label(d: Dictionary) -> String:
	var o: Array = d.get("o", [])
	var i := int(d.get("d", 0))
	return String((o[i] as Array)[0]) if i >= 0 and i < o.size() else ""


## "Decida nesta semana. Sem resposta, vale: Cirurgia." / "Prazo: 13 mar. Sem resposta, vale: ..."
static func due_text(w: GameWorld, d: Dictionary) -> String:
	var due := int(d["due"])
	if due <= w.week:
		return I18n.t("Decida nesta semana. Sem resposta, vale: %s.") % I18n.t(default_label(d))
	return I18n.t("Prazo: %s. Sem resposta, vale: %s.") % [GameWorld.week_short(due), I18n.t(default_label(d))]


## Aplica a escolha (`choice` < 0: a padrão) e tira a decisão da lista. Devolve o texto do que
## aconteceu (para a interface mostrar) ou "" se a decisão não existe mais.
static func resolve(w: GameWorld, id: int, choice: int) -> String:
	var d := by_id(w, id)
	if d.is_empty():
		return ""
	w.decisions.erase(d)
	var opts: Array = d.get("o", [])
	var i := int(d["d"]) if choice < 0 or choice >= opts.size() else choice
	var f := w.fighter(int(d["f"]))
	if int(d["f"]) >= 0 and (f == null or f.retired):
		return ""
	if choice < 0:
		d["auto"] = true
	return _apply(w, d, i, f)


static func _apply(w: GameWorld, d: Dictionary, i: int, f: Fighter) -> String:
	match String(d["k"]):
		"trat":
			return Health.apply_treatment(w, f, d, i)
		"conc":
			return Health.apply_concussion(w, f, d, i)
		"dope":
			return Doping.apply_choice(w, f, d, i)
		"div":
			return WeightPlan.apply_choice(w, f, d, i)
		"crew":
			return Crew.apply_choice(w, d, i)
		"promo":
			return PromoDeal.apply_choice(w, f, d, i)
		"vida":
			return Vida.apply_choice(w, f, d, i)
		"liga":
			return Leagues.apply_choice(w, f, d, i)
		"casa":
			return Houses.apply_choice(w, f, d, i)
		"crise":
			return Social.apply_choice(w, f, d, i)
		"pedido":
			return Pedidos.apply_choice(w, f, d, i)
	return ""


## Semana a semana (antes de a caixa de entrada olhar o mundo): o que passou do prazo sai pela
## padrão, e decisão de quem não está mais na equipe some.
static func week(w: GameWorld) -> void:
	if w.role == "atleta":
		preload("res://scripts/systems/athlete_career.gd").new_week(w)
	for d: Dictionary in w.decisions.duplicate():
		var fid := int(d["f"])
		if fid >= 0:
			var f := w.fighter(fid)
			# O presidente não tem equipe: os pedidos vêm dos nomes do elenco da liga.
			var mine := f != null and (w.is_user_fighter(f) or (w.is_president() and String(d["k"]) == "pedido" and Org.eligible(w, f)))
			if f == null or f.retired or not mine:
				w.decisions.erase(d)
				continue
		if int(d["due"]) < w.week:
			resolve(w, int(d["id"]), -1)
