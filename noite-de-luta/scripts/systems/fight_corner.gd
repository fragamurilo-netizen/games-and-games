extends RefCounted
## O minuto do córner (3.63): no intervalo cada equipe tem tempo para dois cuidados. Vale para os
## dois lados, na luta assistida e na simulada; o jogador escolhe pelo atleta dele e a comissão
## técnica decide quanto cada cuidado rende. Aqui também moram a toalha, o ouvido do atleta aos
## gritos e a abertura que o córner enxerga durante o round.

const PICKS := 2
const ORDER := ["folego", "rosto", "perna", "tatica", "cobrar"]
## [nome, técnico que faz (chave de `quality`), ícone]
const CARE := {
	"folego": ["Recuperar o fôlego", "gas"],
	"rosto": ["Tratar o rosto", "cut"],
	"perna": ["Gelo na perna", "cut"],
	"tatica": ["Passar a leitura", "tac"],
	"cobrar": ["Mexer com o brio", "men"],
}


## Qualidade do córner (0 a 1) em cada cuidado, pela comissão técnica da equipe.
static func quality(team: Team) -> Dictionary:
	if team == null:
		return {"gas": 0.35, "cut": 0.35, "tac": 0.35, "men": 0.35}
	# Fora da casa a qualidade sai da reputação, que muda a cada resultado da semana. Em faixas de dez
	# pontos ela não obriga a correr de novo as lutas já simuladas (ver Career.fight_inputs).
	var q := func(role: String) -> float:
		var v := team.staff_quality(role)
		return (v if team.is_user else snappedf(v, 10.0)) / 100.0
	var head: float = maxf(q.call("striking"), maxf(q.call("wrestling"), q.call("jiujitsu")))
	return {"gas": q.call("fisico"), "cut": q.call("fisio"), "tac": head,
		"men": clampf(0.4 * head + 0.6 * float(q.call("psicologo")), 0.0, 1.0)}


## Quanto cada cuidado faz falta agora (0 a 1). O córner da CPU pega os dois primeiros e a tela
## mostra a mesma leitura.
static func need(e: FightEngine, i: int) -> Dictionary:
	var st: Dictionary = e.s[i]
	var behind := clampf(float(e.corner_balance[i]) * 0.5, -0.5, 1.0)
	var last := e.round_no + 1 >= e.rounds
	return {
		"folego": clampf((0.92 - float(st.st)) * 1.35, 0.0, 1.0),
		"rosto": clampf(float(st.cut) * 0.75 + float(st.swell) * 0.35 + float(st.bleed) * 0.3, 0.0, 1.0),
		"perna": clampf(float(st.legs) * 0.95 + float(st.calf) * 0.5, 0.0, 1.0),
		"tatica": clampf(0.42 + 0.3 * behind, 0.0, 1.0),
		"cobrar": clampf(0.16 + 0.42 * behind + (0.2 if last and behind > 0.0 else 0.0) + 0.25 * maxf(0.0, 0.55 - float(e.pers[i].get("composure", 0.5))), 0.0, 1.0),
	}


## O que dá para fazer: tratar rosto e perna só aparece quando há o que tratar.
static func options(e: FightEngine, i: int) -> Array:
	var n := need(e, i)
	return ORDER.filter(func(k: String) -> bool: return k not in ["rosto", "perna"] or float(n[k]) >= 0.16)


static func suggest(e: FightEngine, i: int) -> Array:
	return ranked(e, i).slice(0, PICKS)


## Os cuidados possíveis, do mais urgente ao menos.
static func ranked(e: FightEngine, i: int) -> Array:
	var n := need(e, i)
	var keys := options(e, i)
	keys.sort_custom(func(a: String, b: String) -> bool: return float(n[a]) > float(n[b]) or (float(n[a]) == float(n[b]) and ORDER.find(a) < ORDER.find(b)))
	return keys


## O cuidado feito agora, antes do próximo round. Devolve {antes/depois} para a tela.
static func apply(e: FightEngine, i: int, picks: Array) -> void:
	var st: Dictionary = e.s[i]
	var q: Dictionary = e.corner_q[i]
	var up := {}
	for k: String in picks.slice(0, PICKS):
		var skill := clampf(float(q.get(String(CARE[k][1]), 0.35)), 0.0, 1.0)
		match k:
			"folego":
				st.st = minf(1.0 - float(st.body) * 0.18, float(st.st) + 0.04 + 0.07 * skill)
			"rosto":
				if e.hurt != null:
					e.hurt.treat(e, i, skill)
				else:
					st.cut = float(st.cut) * (0.86 - 0.3 * skill)
					# Estanca em cada ponto: o total é só a soma deles e voltaria no segundo seguinte.
					var stanch := 0.45 - 0.3 * skill
					for site in 4:
						st.flows[site] = float(st.flows[site]) * stanch
					st.bleed = float(st.bleed) * stanch
					st.swell = float(st.swell) * (0.9 - 0.2 * skill)
				e.incidents.blur[i] = float(e.incidents.blur[i]) * 0.3
			"perna":
				st.legs = float(st.legs) * (0.9 - 0.2 * skill)
				st.calf = float(st.calf) * (0.85 - 0.25 * skill)
				st.sting = 0.0
			"tatica":
				# Quem pensa a luta leva mais do que ouviu para o round.
				var read := (1.2 + 3.0 * skill) * (0.7 + e.f[i].a("qi") / 200.0)
				for a: String in ["maos", "chutes", "defesa", "queda", "def_queda", "clinch", "por_cima", "por_baixo"]:
					up[a] = float(up.get(a, 0.0)) + read
			"cobrar":
				# O frio cresce, o esquentado perde a cabeça.
				var hot := Persona.hothead(e.f[i])
				up["coracao"] = float(up.get("coracao", 0.0)) + 5.0 + 5.0 * skill
				up["potencia"] = float(up.get("potencia", 0.0)) + 1.5 + 2.5 * skill
				up["velocidade"] = float(up.get("velocidade", 0.0)) + 1.0 + 2.0 * skill
				up["defesa"] = float(up.get("defesa", 0.0)) - (5.0 if hot else 1.5)
	if not up.is_empty():
		# A conversa dura o round: `begin_round` zera o relógio antes de valer.
		e.incidents.lift[i] = up
		e.incidents.lift_until[i] = e.round_s
	e.incidents.rebuild(i)


# --- Toalha -------------------------------------------------------------------------------

## Está apanhando a ponto de o córner pensar na toalha?
static func in_trouble(e: FightEngine, i: int) -> bool:
	if e.finished:
		return false
	var st: Dictionary = e.s[i]
	if float(st.rock) > 0.4 or float(st.head) > 2.1:
		return true
	if float(st.head) > 1.35 and float(st.st) < 0.4:
		return true
	return (e.incidents.hurts[i] as Array).any(func(h: Dictionary) -> bool: return int(h.sev) >= 2 and String(h.key) in ["joelho", "ombro", "mao", "costela"])


# --- Gritos -------------------------------------------------------------------------------

## Motivos que podem acabar em resposta atravessada, e não só em grito perdido.
const TEMPER := ["no calor da briga", "ouvindo ordem demais", "contrariado com a equipe"]
## Quem discute com o córner tira o olho do rival por alguns segundos.
const UPSET := {"defesa": -6.0, "qi": -6.0}
const UPSET_S := 18.0


## O atleta ouve o grito? Cabeça fria e boa relação ajudam; balançado, com raiva ou soterrado de
## ordens ele segue no automático. Devolve {ok, why, mood}, com `mood` obedece, ignora ou irrita.
## Sorteio próprio: não mexe na luta.
static func hears(e: FightEngine, i: int, count: int, since: float) -> Dictionary:
	var f: Fighter = e.f[i]
	var st: Dictionary = e.s[i]
	var cool := float(e.pers[i].get("composure", 0.5))
	var parts := {
		"balançado": -0.45 * float(st.rock),
		"no calor da briga": -0.28 * e.grudge - (0.14 if Persona.hothead(f) else 0.0),
		"ouvindo ordem demais": -0.3 * (1.0 - smoothstep(4.0, 22.0, since)),
		"sem gás para obedecer": -0.18 * (1.0 - smoothstep(0.1, 0.35, float(st.st))),
		"contrariado com a equipe": -0.25 * clampf((45.0 - f.morale) / 45.0, 0.0, 1.0),
	}
	var p := 0.82 + (f.a("qi") - 55.0) / 260.0 + 0.16 * (cool - 0.5)
	var why := "a torcida abafou o grito"
	var worst := -0.06
	for k: String in parts:
		p += float(parts[k])
		if float(parts[k]) < worst:
			worst = float(parts[k])
			why = k
	var roll := float(absi(hash([f.id, e.round_no, count, roundi(e.t), "grito"])) % 1000) / 1000.0
	if roll < clampf(p, 0.3, 0.98):
		return {"ok": true, "why": "", "mood": "obedece"}
	var mood := "ignora"
	if why in TEMPER:
		var heat := 0.28 + (0.22 if Persona.hothead(f) else 0.0) + 0.3 * clampf((50.0 - f.morale) / 50.0, 0.0, 1.0)
		heat += 0.07 * minf(4.0, float(count)) - 0.3 * (cool - 0.5)
		if float(absi(hash([f.id, e.round_no, count, roundi(e.t), "resposta"])) % 1000) / 1000.0 < clampf(heat, 0.08, 0.85):
			mood = "irrita"
	return {"ok": false, "why": why, "mood": mood}


## O atleta responde ao córner no meio da troca.
static func upset(e: FightEngine, i: int) -> void:
	e.incidents.push(e, i, UPSET, UPSET_S)


## O motivo numa frase, com o gênero de quem luta.
static func reason(f: Fighter, why: String) -> String:
	var fem := f.is_female()
	match why:
		"balançado":
			return I18n.t("Ainda está balançada.") if fem else I18n.t("Ainda está balançado.")
		"no calor da briga":
			return I18n.t("Entrou no calor da briga.")
		"ouvindo ordem demais":
			return I18n.t("Foi ordem demais em pouco tempo.")
		"sem gás para obedecer":
			return I18n.t("Não tem gás para isso.")
		"contrariado com a equipe":
			return I18n.t("Está de mal com a equipe.")
	return I18n.t("A torcida abafou o grito.")


## A abertura que o córner vê no rival agora: {key, text, plan, add}. Vazio quando não há nenhuma.
## Só usa o que a transmissão também mostra: perna marcada, corpo sentido, corte, mão machucada.
static func opening(e: FightEngine, i: int) -> Dictionary:
	if e.finished or e.pos != "solto":
		return {}
	var o := 1 - i
	var st: Dictionary = e.s[o]
	if float(st.rock) > 0.3:
		return {"key": "acaba", "text": "Ele sentiu! Acaba agora!", "text_f": "Ela sentiu! Acaba agora!", "plan": {"postura": 2, "ritmo": 2, "alvo": 1}, "add": {"maos": 5.0, "velocidade": 3.0, "defesa": -3.0}, "secs": 25.0}
	if e.incidents.has(o, "mao"):
		return {"key": "mao", "text": "A mão dele quebrou! Encurta!", "text_f": "A mão dela quebrou! Encurta!", "plan": {"postura": 2, "distancia": 1}, "add": {"maos": 4.0, "defesa": 3.0}, "secs": 60.0}
	if e.incidents.has(o, "costela") or float(st.body) > 0.75 or float(st.winded) > 0.6:
		return {"key": "corpo", "text": "Bate no corpo!", "text_f": "Bate no corpo!", "plan": {"alvo": 2}, "add": {"maos": 4.0, "chutes": 4.0}, "secs": 50.0}
	if e.incidents.has(o, "joelho") or e.incidents.has(o, "tornozelo") or float(st.legs) > 0.6:
		return {"key": "perna", "text": "Chuta essa perna!", "text_f": "Chuta essa perna!", "plan": {"alvo": 3}, "add": {"chutes": 6.0}, "secs": 50.0}
	if float(st.cut) > 0.7 or float(st.swell) > 1.0:
		return {"key": "corte", "text": "Trabalha no machucado!", "text_f": "Trabalha no machucado!", "plan": {"alvo": 1}, "add": {"maos": 4.0}, "secs": 50.0}
	if float(st.st) < 0.3 and float(e.s[i].st) > float(st.st) + 0.12:
		return {"key": "cansou", "text": "Cansou! Aperta o ritmo!", "text_f": "Cansou! Aperta o ritmo!", "plan": {"ritmo": 2, "postura": 2}, "add": {"velocidade": 4.0, "maos": 3.0}, "secs": 45.0}
	return {}
