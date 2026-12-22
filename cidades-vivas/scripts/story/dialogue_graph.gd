class_name DialogueGraph
extends RefCounted
## Grafo de fala da Maré Alta. Cada fala tem uma chave estável dentro
## da cena. As decisões anteriores liberam respostas e mudam falas posteriores.
## A caixa de fala só mostra; o estado mora aqui e no quadro de missões.

const CAST := {
	"Rô Bastos": "rosangela_bastos",
	"Kaique Farol": "kaique_dos_santos",
	"Aurélio Farias": "aurelio_farias",
	"Mestre Joca": "joaquim_vieira",
	"Tainá Rocha": "taina_rocha",
	"Seu Valdir": "valdir_nascimento",
	"Rodolfo Valadares": "rodolfo_valadares",
	"Marina Kato": "marina_kato",
	"Heitor Prado": "heitor_prado",
	"Cris Prado": "cristina_prado",
	"Wagner Lins": "wagner_lins",
	"Nádia Lopes": "nadia_lopes",
	"Valter Paes": "valter_paes",
	"Bia Monteiro": "beatriz_monteiro",
	"Marcos Rinaldi": "marcos_rinaldi",
	"Helga Brandt": "helga_brandt",
	"Otto Brandt": "otto_brandt",
	"Greta Lenz": "greta_lenz",
	"Raul Pires": "raul_pires",
	"Dom Bento": "dom_bento_de_sa",
	"Francisca Batista": "francisca_batista",
	"Jurandir Lobo": "jurandir_lobo",
	"Iara Tavares": "iara_tavares",
	"Cacique Aruã": "arua",
	"Kauã Pereira": "kaua_pereira",
	"Hugo Prates": "hugo_prates",
	"Caio Valadares": "caio_valadares",
	"Augusto Quintela": "augusto_quintela",
	"Thiago Quintela": "thiago_quintela",
	"Celina Andrade": "celina_andrade",
	"Dário Moura": "dario_moura",
	"Raquel Moura": "raquel_moura",
	"Neide Conceição": "neide_conceicao",
	"Ernesto Acosta": "ernesto_acosta",
}


## Cada nó de fala tem uma saída. A resposta sai do nó de escolha e
## converge na mesma despedida da cena, sem cobrar duas vezes a recompensa.
static func build() -> Dictionary:
	var nodes := {}
	for row: Dictionary in DB.story.missoes + DB.story.get("encerramento", {}).values():
		var prefix := String(row.get("chave", "m%d" % int(row.id)))
		var finish := prefix + "_fim"
		nodes[finish] = {"end": true}
		var tail := _sequence(nodes, prefix + "_saida", row.get("saida", []), finish)
		if row.has("opcoes"):
			var choices: Array = []
			for option: Dictionary in row.opcoes:
				var first := _sequence(nodes, prefix + "_" + option.id, option.resposta, tail)
				choices.append({"option": option, "to": first})
			tail = prefix + "_opcoes"
			nodes[tail] = {"choices": choices}
		_sequence(nodes, prefix, row.cena, tail)
	return {"start": "m1", "nodes": nodes}


static func _sequence(nodes: Dictionary, prefix: String, lines: Array, tail: String) -> String:
	for i in range(lines.size() - 1, -1, -1):
		var line: Dictionary = lines[i]
		var key := prefix if i == 0 else "%s_%d" % [prefix, i]
		nodes[key] = {"speaker": line.ator, "line": line.texto, "next": tail,
				"expr": line.get("expressao", "neutra"), "gesture": line.get("gesto", ""),
				"condition": line.get("se", {}), "remote": line.get("remota", false)}
		tail = key
	return tail


static func _matches(flags: Dictionary, state: Dictionary) -> int:
	var count := 0
	for id in flags:
		if state.get(int(id), "") == flags[id]:
			count += 1
	return count


static func available(option: Dictionary, state: Dictionary) -> bool:
	var needed: Dictionary = option.get("apoios", {})
	var support := _matches(needed, state)
	if support < int(option.get("minimo", needed.size())) or support > int(option.get("maximo", needed.size())):
		return false
	return not option.has("alternativas") or _matches(option.alternativas, state) > 0


static func eligible(line: Dictionary, state: Dictionary) -> bool:
	var required: Dictionary = line.get("condition", {})
	return _matches(required, state) == required.size()


static func problems(graph: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var nodes: Dictionary = graph.get("nodes", {})
	var options := {}
	var roots := []
	for row: Dictionary in DB.story.missoes:
		roots.append("m%d" % int(row.id))
		var ids: Array = []
		var open := false
		for op: Dictionary in row.get("opcoes", []):
			if op.id in ids or op.texto.is_empty() or op.registro.is_empty():
				out.append("Opção inválida na missão %d" % row.id)
			ids.append(op.id)
			if available(op, {}):
				open = true
			elif not op.has("motivo"):
				out.append("Opção bloqueada sem motivo em %s" % op.id)
			for field in ["apoios", "alternativas"]:
				_validate(op.get(field, {}), options, out)
		if not ids.is_empty() and not open:
			out.append("Não há saída garantida na missão %d" % row.id)
		options[int(row.id)] = ids
	for extra: Dictionary in DB.story.get("encerramento", {}).values():
		roots.append(extra.chave)
	var reached := {}
	var pending := roots.duplicate()
	while not pending.is_empty():
		var id: String = pending.pop_back()
		if reached.has(id):
			continue
		if not nodes.has(id):
			out.append("Falta o nó %s" % id)
			continue
		reached[id] = true
		var node: Dictionary = nodes[id]
		if node.get("end", false):
			continue
		if node.has("choices"):
			for branch: Dictionary in node.choices:
				pending.append(branch.to)
		elif node.has("next"):
			pending.append(node.next)
			_validate(node.condition, options, out)
			if not DB.characters.has(node.speaker) or node.line.is_empty() or node.expr not in DialogueBox.EXPRESSIONS:
				out.append("Fala inválida em %s" % id)
		else:
			out.append("Sem saída em %s" % id)
	if reached.size() != nodes.size():
		out.append("Nó fora da campanha")
	return out


static func _validate(flags: Dictionary, options: Dictionary, out: PackedStringArray) -> void:
	for id in flags:
		if flags[id] not in options.get(int(id), []):
			out.append("Escolha desconhecida em %s · %s" % [id, flags[id]])


static func speaker_for(quem: String) -> String:
	if quem == "—" or quem.is_empty():
		return "protagonista" if DB.characters.has("protagonista") else ""
	if CAST.has(quem) and DB.characters.has(CAST[quem]):
		return CAST[quem]
	var token := quem.split(" ")[0]
	for id in DB.characters:
		var nome := String((DB.characters[id] as Dictionary).get("nome", ""))
		if token != "" and token != "—" and nome.contains(token):
			return String(id)
	return ""
