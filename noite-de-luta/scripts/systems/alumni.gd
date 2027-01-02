class_name Alumni
extends RefCounted
## Ex-atletas: quem passou pela academia e saiu (dispensado, sem renovação, infeliz) ou pendurou
## as luvas vestindo a camisa dela. A passagem fica na ficha do lutador (`Fighter.past_teams`):
## {t (equipe), n (nome da equipe), s (chegada), e (saída), why, v, d, x (vitórias, derrotas e
## empates na equipe), tt (cinturões na equipe)}.

const MAX_STINTS := 8
const WHY_TEXT := {
	"dispensado": "Dispensado",
	"nao_renovou": "Não renovou",
	"infeliz": "Saiu insatisfeito",
	"fim_contrato": "Fim de contrato",
	"aposentou": "Aposentou-se",
	"saiu": "Saiu",
}


## Chegou numa equipe: marca a data para a conta da passagem.
static func joined(w: GameWorld, f: Fighter) -> void:
	f.team_since = w.week


## Antes de `team_id` mudar: guarda a passagem pela equipe atual.
static func left(w: GameWorld, f: Fighter, why: String) -> void:
	if f == null or f.team_id < 0:
		return
	Memoria.saiu(w, f, why)
	var t := w.team(f.team_id)
	var since := f.team_since
	var rec := _record_since(f, since)
	var st := {"t": f.team_id, "n": t.name if t != null else "", "s": since, "e": w.week, "why": why,
		"v": int(rec[0]), "d": int(rec[1]), "x": int(rec[2]), "tt": int(rec[3])}
	f.past_teams.append(st)
	if f.past_teams.size() > MAX_STINTS:
		f.past_teams.remove_at(0)
	f.team_since = -999


## [vitórias, derrotas, empates, cinturões] desde a semana `since` (-999 = o histórico todo).
static func _record_since(f: Fighter, since: int) -> Array:
	var r := [0, 0, 0, 0]
	for h: Dictionary in f.history:
		if int(h.get("week", 0)) < since:
			continue
		var res := String(h.get("res", ""))
		if res == "V":
			r[0] += 1
			if bool(h.get("title", false)):
				r[3] += 1
		elif res == "D":
			r[1] += 1
		elif res == "E":
			r[2] += 1
	return r


## Já treinaram juntos na mesma academia (um saiu, o outro ficou, ou os dois passaram por lá)?
static func were_teammates(w: GameWorld, fa: Fighter, fb: Fighter) -> bool:
	if fa == null or fb == null:
		return false
	var ta := _teams_of(fa)
	var tb := _teams_of(fb)
	for t: int in ta:
		if tb.has(t):
			return fa.team_id != fb.team_id or fa.team_id < 0
	return false


static func _teams_of(f: Fighter) -> Array:
	var out: Array = []
	if f.team_id >= 0:
		out.append(f.team_id)
	for st: Dictionary in f.past_teams:
		var t := int(st.get("t", -1))
		if t >= 0 and not out.has(t):
			out.append(t)
	return out


## Ex-atletas da equipe `team_id`, da saída mais recente para a mais antiga:
## [[Fighter, passagem], ...]. Quem se aposentou na equipe entra com why "aposentou".
static func of_team(w: GameWorld, team_id: int) -> Array:
	var out: Array = []
	for f: Fighter in w.fighters.values():
		if f.team_id == team_id and f.retired:
			var rec := _record_since(f, f.team_since)
			out.append([f, {"t": team_id, "s": f.team_since, "e": f.retired_week, "why": "aposentou",
				"v": int(rec[0]), "d": int(rec[1]), "x": int(rec[2]), "tt": int(rec[3])}])
			continue
		for i in range(f.past_teams.size() - 1, -1, -1):
			var st: Dictionary = f.past_teams[i]
			if int(st.get("t", -1)) == team_id:
				out.append([f, st])
				break
	out.sort_custom(func(x: Array, y: Array) -> bool: return int(x[1].get("e", 0)) > int(y[1].get("e", 0)))
	return out


static func why_text(key: String) -> String:
	return String(WHY_TEXT.get(key, key))


## Onde está agora: "Aposentado", "Sem equipe" ou o nome da academia.
static func now_text(w: GameWorld, f: Fighter) -> String:
	if f.retired:
		return "Aposentada" if f.is_female() else "Aposentado"
	if f.team_id < 0:
		return "Sem equipe"
	var t := w.team(f.team_id)
	return t.name if t != null else "Sem equipe"


## "3 lutas · 2V 1D", com o cinturão quando houve.
static func stint_text(st: Dictionary) -> String:
	var v := int(st.get("v", 0))
	var d := int(st.get("d", 0))
	var x := int(st.get("x", 0))
	var n := v + d + x
	if n == 0:
		return "Não lutou pela equipe"
	var t := "%s · %d-%d" % [Fmt.plural(n, "luta", "lutas"), v, d]
	if x > 0:
		t += "-%d" % x
	if int(st.get("tt", 0)) > 0:
		t += " · " + Fmt.plural(int(st.get("tt", 0)), "cinturão", "cinturões")
	return t
