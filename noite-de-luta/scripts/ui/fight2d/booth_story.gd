extends RefCounted
## O que a mesa da cabine sabe antes da luta (4.63): a sequência de cada um, o cinturão, a balança, a volta depois de muito
## tempo parado, e o que separa os dois. Tudo sai da ficha e do contrato da luta, sem sorteio e sem inventar.
## Devolve as chaves das falas (`conta_*` e `abre_*` em tools/audio/locucao/falas.txt), da história mais rara para a mais comum.


## A história de `f` para contar enquanto ele caminha.
## `d`: {week, age, rank (0 campeão, -1 fora), title, home, missed, late, fresh}. `fresh`: a ficha ainda é a de antes da luta.
static func of(f: Fighter, d: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var wins := int(f.record.get("w", 0))
	var losses := int(f.record.get("l", 0))
	var fresh: bool = d.get("fresh", true)
	var unbeaten := fresh and losses == 0 and wins >= 5
	if d.get("missed", false):
		out.append("conta_peso")
	if d.get("late", false):
		out.append("conta_hora")
	if d.get("title", false) and fresh:
		if int(d.get("rank", -1)) == 0:
			out.append("conta_defesa%d" % clampi(f.title_defenses + 1, 1, 6))
		elif f.titles_won > 0:
			out.append("conta_ex")
		elif not f.history.any(func(h: Dictionary) -> bool: return bool(h.get("title", false))):
			out.append("conta_desafia")
	if unbeaten:
		out.append("conta_invicto")
	elif fresh and f.streak >= 5:
		out.append("conta_seq%d" % mini(f.streak, 10))
	elif fresh and f.streak <= -3:
		out.append("conta_perde3")
	if fresh and f.last_fight_week > -900 and int(d.get("week", 0)) - f.last_fight_week >= 54:
		out.append("conta_volta")
	if d.get("home", false):
		out.append("conta_casa")
	if fresh and not unbeaten and f.streak in [3, 4]:
		out.append("conta_seq%d" % f.streak)
	if wins >= 6:
		if int(f.record.get("ko_w", 0)) >= 0.7 * wins:
			out.append("conta_ko")
		elif int(f.record.get("sub_w", 0)) >= 0.6 * wins:
			out.append("conta_fin")
	if fresh and f.streak == -2:
		out.append("conta_perde2")
	if not d.get("title", false) and int(d.get("rank", -1)) in [1, 2, 3]:
		out.append("conta_topo")
	var years := int(d.get("age", 28))
	if years >= 38:
		out.append("conta_quarenta")
	elif years <= 22:
		out.append("conta_garoto")
	if wins + losses >= 31:
		out.append("conta_veterano")
	if int(f.record.get("ko_l", 0)) >= 2:
		out.append("conta_queixo")
	if wins >= 6 and int(f.record.get("dec_w", 0)) >= 0.65 * wins:
		out.append("conta_dec")
	return out


## O que separa (ou junta) os dois. `d`: {farpas, rival, rematch, unbeaten, home, ranks: [a, b], ages: [a, b], reach, styles}.
static func pair(a: Fighter, b: Fighter, d: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if d.get("farpas", false):
		out.append("abre_farpas")
	if d.get("rival", false):
		out.append("abre_rival")
	elif d.get("rematch", false):
		out.append("abre_revanche")
	var ranks: Array = d.get("ranks", [-1, -1])
	if not d.get("title", false) and int(ranks[0]) in range(1, 7) and int(ranks[1]) in range(1, 7):
		out.append("abre_ranking")
	if d.get("unbeaten", false):
		out.append("abre_invicto")
	var ages: Array = d.get("ages", [0, 0])
	if absi(int(ages[0]) - int(ages[1])) >= 10:
		out.append("abre_idade")
	if a != null and b != null:
		if absi(a.height_cm - b.height_cm) >= 10:
			out.append("abre_altura")
	if d.get("reach", false) and not "abre_altura" in out:
		out.append("estilo_alcance")
	if a != null and b != null:
		if a.southpaw != b.southpaw and not a.vida.has("alterna") and not b.vida.has("alterna"):
			out.append("abre_guarda")
		if _ends(a) and _ends(b):
			out.append("abre_nocaute")
	if d.get("home", false):
		out.append("abre_casa")
	var kinds: Array = d.get("styles", [])
	if kinds.size() == 2:
		out.append("estilo_misto" if kinds[0] != kinds[1] else ("estilo_chao" if kinds[0] == "chao" else "estilo_trocacao"))
	return out


## Quem quase nunca vai aos juízes.
static func _ends(f: Fighter) -> bool:
	var wins := int(f.record.get("w", 0))
	return wins >= 6 and int(f.record.get("ko_w", 0)) + int(f.record.get("sub_w", 0)) >= 0.78 * wins


## A frase de quem venceu, tirada do que a mesa contou na entrada. "" quando nada disso vale.
static func outro(mine: Array, other: Array, title: bool) -> String:
	if "conta_invicto" in other:
		return "fim_cai"
	if "conta_hora" in mine:
		return "fim_hora"
	if "conta_invicto" in mine:
		return "fim_segue"
	if title:
		return ""
	for k: String in mine:
		if k.begins_with("conta_seq"):
			return "fim_seq"
	for pick: Array in [["conta_perde3", "fim_jejum"], ["conta_perde2", "fim_jejum"], ["conta_casa", "fim_casa"], ["conta_topo", "fim_topo"]]:
		if pick[0] in mine:
			return pick[1]
	return ""
