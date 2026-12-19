class_name DialogueGraph
extends RefCounted
## Grafo de fala da Maré Alta. Cada missão é um nó com uma fala e, nas escolhas,
## um ramo por opção. O custo da escolha fica na transição, não num nó que se revisita.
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


static func build() -> Dictionary:
	var nodes := {}
	for row in DB.story.get("missoes", []):
		var id := int(row["id"])
		var speaker := speaker_for(String(row.get("quem", "")))
		var start := "m%d" % id
		var end_id := "m%d_fim" % id
		nodes[end_id] = {"end": true}
		if row.get("escolha", false):
			var choices: Array = []
			for op in row.get("opcoes", []):
				var nid := "m%d_%s" % [id, op["id"]]
				nodes[nid] = {"speaker": speaker, "line": String(op["texto"]), "set": {"escolha": String(op["id"])}, "next": end_id}
				choices.append({"text": String(op["texto"]), "to": nid, "id": String(op["id"])})
			nodes[start] = {"speaker": speaker, "line": String(row["resumo"]), "choices": choices}
		else:
			nodes[start] = {"speaker": speaker, "line": String(row["resumo"]), "next": end_id}
	return {"start": "m1", "nodes": nodes}


static func problems(graph: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	var nodes: Dictionary = graph.get("nodes", {})
	if not nodes.has(String(graph.get("start", ""))):
		out.append("sem nó inicial")
	for id in nodes:
		var node: Dictionary = nodes[id]
		var exits := 0
		if node.get("end", false):
			exits += 1
		if node.has("next"):
			exits += 1
			if not nodes.has(String(node["next"])):
				out.append("%s aponta para %s, que não existe" % [id, node["next"]])
		if node.has("choices"):
			exits += 1
			for choice in node["choices"]:
				if not nodes.has(String(choice.get("to", ""))):
					out.append("%s tem escolha sem destino" % id)
		if exits == 0:
			out.append("%s não tem saída" % id)
		var speaker := String(node.get("speaker", ""))
		if speaker != "" and not DB.characters.has(speaker):
			out.append("%s fala com %s, que não está no elenco" % [id, speaker])
	for row in DB.story.get("missoes", []):
		if not nodes.has("m%d" % int(row["id"])):
			out.append("missão %s sem fala" % row["id"])
	return out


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
