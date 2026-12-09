class_name Evolution
extends RefCounted
## Acompanhamento da evolução de quem o jogador cuida (a equipe dele e quem ele segue):
## - diário de atributos (`Fighter.alog`): cada ponto que sobe ou desce, com a semana e a causa
##   (treino, camp, idade, sequela). A ficha mostra o que mudou nos últimos meses e por quê;
## - nota de cada luta (0 a 100, gravada no histórico como "pf" para todo mundo): golpes
##   conectados e sofridos, quedas, controle, dano e o resultado. A carreira mostra a curva das
##   notas e a média das últimas lutas.

const CAUSES := {"treino": "Treino", "camp": "Camp", "idade": "Idade", "sequela": "Sequela", "lesao": "Lesão", "editor": "Editor", "luta": "Lição da luta"}
const MAX_LOG := 90


static func tracked(w: GameWorld, f: Fighter) -> bool:
	return w != null and f != null and (w.is_user_fighter(f) or w.is_followed(f))


## Um ponto que mudou. Na mesma semana, mesma causa e mesmo atributo, soma na linha que já existe.
static func note(w: GameWorld, f: Fighter, attr: String, delta: float, cause: String) -> void:
	if is_zero_approx(delta) or not tracked(w, f):
		return
	if not f.alog.is_empty():
		var last: Array = f.alog.back()
		if int(last[0]) == w.week and String(last[1]) == attr and String(last[3]) == cause:
			last[2] = snappedf(float(last[2]) + delta, 0.1)
			return
	f.alog.append([w.week, attr, snappedf(delta, 0.1), cause])
	if f.alog.size() > MAX_LOG:
		f.alog = f.alog.slice(f.alog.size() - MAX_LOG)


## Variação de cada atributo desde a semana `since`: {atributo: soma}.
static func changes_since(f: Fighter, since: int) -> Dictionary:
	var out := {}
	for e: Array in f.alog:
		if int(e[0]) < since:
			continue
		var k := String(e[1])
		out[k] = snappedf(float(out.get(k, 0.0)) + float(e[2]), 0.1)
	return out


## Quanto cada causa mexeu desde `since`: {causa: [ganhos, perdas]}.
static func by_cause(f: Fighter, since: int) -> Dictionary:
	var out := {}
	for e: Array in f.alog:
		if int(e[0]) < since:
			continue
		var c := String(e[3])
		if not out.has(c):
			out[c] = [0.0, 0.0]
		var d := float(e[2])
		if d > 0.0:
			out[c][0] = float(out[c][0]) + d
		else:
			out[c][1] = float(out[c][1]) + d
	return out


## As últimas linhas do diário, da mais nova para a mais velha.
static func recent(f: Fighter, n: int = 12) -> Array:
	var out: Array = []
	for i in range(f.alog.size() - 1, -1, -1):
		out.append(f.alog[i])
		if out.size() >= n:
			break
	return out


static func cause_name(c: String) -> String:
	return String(CAUSES.get(c, c))


# --- Nota da luta ---------------------------------------------------------------------------

## Nota de desempenho de um lado da luta (0 a 100). 50 é uma luta parelha e honesta.
static func fight_score(e: FightEngine, side: int, won: bool, method: String) -> int:
	if e == null or e.s.size() < 2:
		return 50 if not won else 60
	var me: Dictionary = (e.s[side] as Dictionary).get("total", {})
	var op: Dictionary = (e.s[1 - side] as Dictionary).get("total", {})
	var land := float(me.get("sig_land", 0))
	var took := float(op.get("sig_land", 0))
	var td := float(me.get("td", 0))
	var tdt := float(op.get("td", 0))
	var ctrl := float(me.get("ctrl", 0.0))
	var octrl := float(op.get("ctrl", 0.0))
	var kd := float(me.get("kd", 0))
	var okd := float(op.get("kd", 0))
	var dmg := float(me.get("dmg", 0.0))
	var odmg := float(op.get("dmg", 0.0))
	var sc := 50.0
	sc += clampf((land - took) * 0.55, -18.0, 18.0)
	sc += clampf((td - tdt) * 2.5, -8.0, 8.0)
	sc += clampf((ctrl - octrl) / 30.0, -8.0, 8.0)
	sc += (kd - okd) * 6.0
	sc += clampf((dmg - odmg) * 3.0, -10.0, 10.0)
	if won:
		sc += 8.0 + (10.0 if method in ["KO", "TKO", "FIN"] else 0.0)
	elif method in ["KO", "TKO", "FIN"]:
		sc -= 10.0
	return int(clampf(round(sc), 5.0, 99.0))


## Notas das lutas do histórico, da mais velha para a mais nova (as que têm nota).
static func scores(f: Fighter, n: int = 12) -> Array:
	var out: Array = []
	for h: Dictionary in f.history:
		if h.has("pf"):
			out.append(int(h["pf"]))
	return out.slice(maxi(0, out.size() - n))


static func avg_score(f: Fighter, n: int = 5) -> float:
	var s := scores(f, n)
	if s.is_empty():
		return -1.0
	var t := 0.0
	for x: int in s:
		t += float(x)
	return t / float(s.size())


static func score_label(sc: int) -> String:
	if sc >= 85:
		return "Atuação de gala"
	if sc >= 70:
		return "Grande atuação"
	if sc >= 55:
		return "Boa atuação"
	if sc >= 42:
		return "Atuação regular"
	if sc >= 28:
		return "Noite difícil"
	return "Noite para esquecer"
