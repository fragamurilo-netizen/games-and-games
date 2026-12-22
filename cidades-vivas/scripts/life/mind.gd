class_name Mind
extends RefCounted
## A cabeça de uma pessoa: o jeito dela em seis eixos (sai dos traços e de um sorteio fixo pelo
## número da pessoa, então é sempre a mesma), o que está sentindo agora (emoções que sobem com o
## que acontece e passam com o tempo), o que lembra (com peso: o que marcou fica, o resto some),
## o que pensa de cada um que conhece e do jogador, e o que está fazendo por reação.
## Só dados e contas pequenas; quem decide e age é o LifeSystem.

const MAX_MEM := 24
const PLAYER := -1

var axes: Dictionary = {}          # eixo -> 0..1
var emo: Dictionary = {}           # emoção -> 0..1
var mem: Array = []                # [{t, chave, texto, quem, pos, peso, val, viu}]
var opinion: Dictionary = {}       # id (ou PLAYER) -> -1..1
var react := ""                    # resposta em andamento
var react_pri := 0
var react_until := 0.0             # minuto de jogo em que a reação acaba
var chat_cd := 0.0                 # minuto de jogo a partir do qual aceita conversar de novo
var last_topic := ""               # evita repetir o mesmo assunto em duas rodas seguidas
var met: Dictionary = {}           # id -> minuto da última conversa ou cumprimento
var day_rolled := -1               # último dia em que os acontecimentos do dia foram sorteados
var pending: Dictionary = {}       # chamado a fazer quando a reação acabar


## Jeito da pessoa sem criar a cabeça inteira (usado para montar a agenda de quem está longe).
static func axes_for(p: Person, cfg: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var r := RandomNumberGenerator.new()
	r.seed = hash(p.id * 2654435761 + 1013)
	for ax: String in cfg.get("eixos", []):
		out[ax] = clampf(r.randfn(0.5, 0.16), 0.05, 0.95)
	var tr: Dictionary = cfg.get("tracos", {})
	for t in p.traits:
		var d: Dictionary = tr.get(t, {})
		for ax in d:
			out[ax] = clampf(float(out.get(ax, 0.5)) + float(d[ax]), 0.0, 1.0)
	# criança é mais medrosa e mais curiosa; idoso, mais cauteloso
	if p.age < 13:
		out["coragem"] = float(out.get("coragem", 0.5)) * 0.6
		out["abertura"] = minf(float(out.get("abertura", 0.5)) + 0.15, 1.0)
	elif p.age >= 65:
		out["coragem"] = float(out.get("coragem", 0.5)) * 0.85
	return out


func axis(k: String) -> float:
	return float(axes.get(k, 0.5))


func feel(id: String, amount: float) -> void:
	emo[id] = clampf(float(emo.get(id, 0.0)) + amount, 0.0, 1.0)


func decay(dmin: float, cfg: Dictionary) -> void:
	if dmin <= 0.0:
		return
	var defs: Dictionary = cfg.get("emocoes", {})
	for id in emo.keys():
		var hl := float((defs.get(id, {}) as Dictionary).get("meia_vida", 30.0))
		var v := float(emo[id]) * pow(0.5, dmin / maxf(hl, 0.1))
		if v < 0.02:
			emo.erase(id)
		else:
			emo[id] = v


## A emoção mais forte agora ("" se nenhuma passa de 0,25).
func dominant() -> String:
	var best := ""
	var bv := 0.25
	for id in emo:
		if float(emo[id]) > bv:
			bv = float(emo[id])
			best = id
	return best


func remember(t: float, key: String, text: String, weight: float, valence: float, who := -2, pos := Vector3.INF, saw := true) -> bool:
	## Devolve falso se a pessoa já sabia disso (mesma chave): só reforça.
	for m: Dictionary in mem:
		if m["chave"] == key:
			m["peso"] = maxf(float(m["peso"]), weight)
			m["viu"] = bool(m["viu"]) or saw
			return false
	mem.append({"t": t, "chave": key, "texto": text, "quem": who, "pos": pos, "peso": weight, "val": valence, "viu": saw})
	if mem.size() > MAX_MEM:
		# esquece o que menos marcou (o peso cai pela metade a cada dois dias)
		var worst := 0
		var ws := INF
		for i in mem.size():
			var s := salience(mem[i], t)
			if s < ws:
				ws = s
				worst = i
		mem.remove_at(worst)
	return true


static func salience(m: Dictionary, now: float) -> float:
	return float(m["peso"]) * pow(0.5, maxf(now - float(m["t"]), 0.0) / 2880.0)


## A lembrança que mais pesa agora ({} se nada marcou).
func top_memory(now: float, min_s := 0.12) -> Dictionary:
	var best: Dictionary = {}
	var bs := min_s
	for m: Dictionary in mem:
		var s := salience(m, now)
		if s > bs:
			bs = s
			best = m
	return best


func knows(key: String) -> bool:
	for m: Dictionary in mem:
		if m["chave"] == key:
			return true
	return false


func opinion_of(id: int) -> float:
	return float(opinion.get(id, 0.0))


func shift_opinion(id: int, d: float) -> void:
	opinion[id] = clampf(opinion_of(id) + d, -1.0, 1.0)


func busy(now: float) -> bool:
	return react != "" and now < react_until


func clear_reaction() -> void:
	react = ""
	react_pri = 0
	pending = {}
