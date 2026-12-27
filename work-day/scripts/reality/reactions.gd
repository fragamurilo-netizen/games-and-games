extends RefCounted
## Como as pessoas reagem umas às outras na tela, quadro a quadro: para onde olham, o que o rosto entrega e quanto
## tempo levam para perceber. Lê a simulação (relação, leitura do gesto, traços) e só mexe nos corpos.
## Ninguém reage igual: a mesma frase arranca riso de um, revirada de olho de outro e silêncio de um terceiro.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const LOUD := ["grito", "xinga", "ameaca", "acusacao", "confronta_mentira"]
const HOSTILE := ["grito", "xinga", "ameaca", "acusacao", "confronta_mentira", "critica", "provocacao", "rebate", "rompe_alianca", "ironia"]
const KISS := ["beijar", "beijo_longo", "amasso"]
## Emoção que a fala pede no rosto de quem fala, e com que força.
const FACE := {"grito": ["raiva", 0.95], "xinga": ["raiva", 1.0], "ameaca": ["raiva", 0.8], "acusacao": ["raiva", 0.75], "confronta_mentira": ["raiva", 0.7], "critica": ["frustracao", 0.55], "provocacao": ["desconfianca", 0.5], "rebate": ["raiva", 0.55],
	"desabafo": ["tristeza", 0.7], "lamenta": ["tristeza", 0.6], "pede_desculpa": ["culpa", 0.75], "piada": ["felicidade", 0.7], "riso": ["euforia", 0.8], "comemora": ["euforia", 0.95], "elogio": ["felicidade", 0.55], "agradece": ["felicidade", 0.5],
	"flerte": ["felicidade", 0.5], "flerte_aceita": ["felicidade", 0.7], "chamego": ["felicidade", 0.6], "segredo": ["ansiedade", 0.5], "fofoca": ["entusiasmo", 0.6], "reage_fofoca": ["entusiasmo", 0.6], "duvida": ["desconfianca", 0.6], "aparta": ["ansiedade", 0.7],
	"aparta_reage": ["raiva", 0.8], "chama_quarto": ["esperanca", 0.6], "aceita_quarto": ["felicidade", 0.7], "promete": ["esperanca", 0.4], "defesa_propria": ["frustracao", 0.6], "defende_terceiro": ["orgulho", 0.5]}

var s: RefCounted
var stage: RefCounted
var avatars: Dictionary = {}
var audio: Node
var rng := RandomNumberGenerator.new()
var _heard: Dictionary = {}      # conversa -> tempo da última fala tratada
var _eyes: Dictionary = {}       # pessoa -> {at: id ou -1, off: Vector3, t: segundos que faltam, kind}
var _noise: Dictionary = {}      # sala -> {who, t}
var _kissed: Dictionary = {}
var _laughed: Dictionary = {}    # sala -> até quando o riso já contagiou
var _social: Dictionary = {}     # pessoa -> {t, e, w}: ciúme ou inveja de quem está vendo a cena


func setup(season: RefCounted, st: RefCounted, av: Dictionary, au: Node) -> void:
	s = season
	stage = st
	avatars = av
	audio = au
	rng.randomize()
	_heard.clear()
	_eyes.clear()
	_noise.clear()
	_kissed.clear()
	_social.clear()
	_laughed.clear()


func r(a: RefCounted, b: int, ix: int) -> float:
	return (a.rel[b] as PackedFloat32Array)[ix] if b >= 0 and b != a.id else 0.0


# ------------------------------------------------------------------ reações

func force(p: RefCounted) -> float:
	## O quanto a pessoa mostra o que sente.
	return clampf(0.62 + (p.t("extroversao") - 0.5) * 0.5 + (p.t("sensibilidade") - 0.5) * 0.35 - (p.t("autocontrole") - 0.5) * 0.6 + p.drunk * 0.25, 0.3, 1.1)


func delay(p: RefCounted, dist := 0.0) -> float:
	## Tempo de perceber: gente atenta reage antes, quem bebeu reage depois.
	return 0.16 + rng.randf() * 0.32 + (1.0 - p.t("leitura_social")) * 0.35 + p.drunk * 0.45 + dist * 0.035


func do(p: RefCounted, kind: String, k := 1.0, dist := 0.0) -> void:
	if kind == "" or not avatars.has(p.id):
		return
	avatars[p.id].react(kind, force(p) * k, delay(p, dist))
	if kind in ["riso", "gargalhada"]:
		_catch(p, 0.75 if kind == "gargalhada" else 0.35)
	if audio != null and kind in ["riso", "gargalhada", "suspira"] and rng.randf() < 0.4 and dist < 5.0:
		audio.react("riso" if kind != "suspira" else "suspiro", p.voz, avatars[p.id].head_pos(), p.id)


func _catch(p: RefCounted, k: float) -> void:
	## Riso pega: quem está perto e de bem com a pessoa ri um instante depois, cada um menos que o anterior.
	if s.now < float(_laughed.get(p.room, -1.0)) and s.now > float(_laughed.get(p.room, -1.0)) - 60.0:
		return
	_laughed[p.room] = s.now + 5.0
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if o == p.id or q.room != p.room or not avatars.has(o) or q.act.get("id", "") in ["dormir", "cochilar", "banho", "ducha", "passar_mal", "banheiro"]:
			continue
		var d: float = s.pos_at(q).distance_to(s.pos_at(p))
		var like: float = r(q, p.id, Defs.AFIN) - r(q, p.id, Defs.RESS) - q.emo[1] * 0.6 - q.emo[3] * 0.6
		if d > 3.5 or like < -0.15 or rng.randf() > k * (0.45 + 0.4 * q.t("empatia") + like * 0.4):
			continue
		avatars[o].react(pick({"riso": 0.5 + q.t("humor") * 0.6, "sorriso": 1.0, "riso_preso": 0.3}), force(q) * 0.8, delay(q, d) + 0.35)
		if rng.randf() < 0.6:
			_eyes[o] = {"at": p.id, "t": rng.randf_range(1.0, 2.6), "off": Vector3.ZERO, "wait": 0.3}


func pick(o: Dictionary) -> String:
	## Sorteio com peso: o temperamento inclina, não determina.
	var tot := 0.0
	for k: String in o:
		o[k] = maxf(0.0, float(o[k]))
		tot += o[k]
	if tot <= 0.0:
		return ""
	var x := rng.randf() * tot
	for k: String in o:
		x -= o[k]
		if x <= 0.0:
			return k
	return ""


func listener(p: RefCounted, sp: int, mv: String, c: Dictionary) -> String:
	## O que escapa no corpo de quem ouviu a fala.
	var warm := r(p, sp, Defs.AFIN) + r(p, sp, Defs.INTI) * 0.5
	var sore := r(p, sp, Defs.RESS) + r(p, sp, Defs.RIVA) * 0.6
	var read := str(c["read"]) if p.id == c["b"] else ""
	match mv:
		"piada", "riso":
			if read == "deboche" or sore > 0.5:
				return pick({"revira_olhos": 1.0, "trinca": sore, "sorriso_torto": 0.6, "bufa": 0.5})
			return pick({"riso": 0.6 + p.t("humor") + warm, "gargalhada": (p.t("humor") + p.t("extroversao") - 0.9) * 1.1 + warm * 0.4, "sorriso": 0.8, "riso_preso": 0.3, "nega": 0.25, "testa": 0.2 if warm > 0.2 else 0.0})
		"grito", "xinga", "ameaca", "acusacao", "confronta_mentira":
			return pick({"trinca": 0.4 + p.t("agressividade") * 1.4, "bufa": 0.3 + p.t("orgulho"), "recua": 0.2 + (1.0 - p.t("autoconfianca")) + r(p, sp, Defs.MEDO) * 2.0, "olhos_molhados": p.t("sensibilidade") * 1.3 - 0.35, "nega": 0.6, "engole": p.t("evita_conflito"),
				"revira_olhos": 0.2 + p.t("humor") * 0.5, "abana": 0.4 * p.t("autoconfianca"), "boca_aberta": 0.35, "cruza": 0.4, "esfrega_braco": p.t("inseguranca") * 0.6})
		"critica", "provocacao", "rebate", "ironia", "rompe_alianca", "recusa_alianca":
			return pick({"duvida": 0.6, "bufa": 0.3 + p.t("orgulho") * 0.8, "nega": 0.6, "engole": p.t("inseguranca"), "revira_olhos": 0.5, "sorriso_torto": 0.4 * p.t("autocontrole"), "cruza": 0.5, "desvia": p.t("evita_conflito") * 0.8})
		"elogio", "agradece", "convite_danca":
			if read in ["tatica", "falsidade", "manipulacao"]:
				return pick({"duvida": 1.0, "sorriso_torto": 1.0})
			return pick({"sorriso": 1.0, "cora": p.t("inseguranca") * 0.8 + r(p, sp, Defs.ATRA), "mao_peito": p.t("sensibilidade") * 0.7, "riso_preso": 0.2})
		"flerte", "flerte_aceita", "chamego", "chama_quarto", "aceita_quarto":
			var at := r(p, sp, Defs.ATRA)
			if at < 0.2:
				return pick({"desvia": 1.0, "recua": 0.5, "sorriso_torto": 0.6, "coca_nuca": 0.5})
			return pick({"cora": 0.5 + at + p.t("inseguranca") * 0.5, "sorriso": 1.0, "riso_preso": 0.6, "engole": 0.3})
		"fofoca", "segredo", "reage_segredo", "reage_fofoca":
			return pick({"boca_aberta": 0.4 + p.t("fofoca") * 0.9, "espanto": 0.8, "chega_perto": 0.5 + p.t("fofoca") * 0.8, "mao_queixo": p.t("leitura_social") * 0.4, "duvida": 0.3 + p.t("leitura_social") * 0.6, "riso_preso": 0.35, "testa": 0.25, "nega": 0.3})
		"desabafo", "lamenta":
			return pick({"concorda": 0.7, "olhos_molhados": p.t("empatia") * p.t("sensibilidade") * 1.6, "mao_peito": p.t("empatia") * 0.8, "chega_perto": p.t("empatia") * 0.7, "suspira": 0.3, "desvia": 0.6 - p.t("empatia")})
		"consolo", "conselho", "aparta":
			return pick({"suspira": 0.9, "concorda": 0.7, "olhos_molhados": p.emo[1] * 1.5, "cobre_rosto": p.emo[1] * 1.1, "bufa": p.emo[3]})
		"mente":
			return pick({"duvida": p.t("leitura_social") * 1.4, "concorda": 0.5, "espanto": 0.6})
		"combina_voto", "estrategia", "propoe_alianca", "promete", "indica", "declara_voto":
			return pick({"concorda": 1.0 if c["ok"] else 0.2, "duvida": 0.5 + float(not c["ok"]), "engole": p.t("inseguranca") * 0.6, "encolhe": 0.25, "cruza": 0.2, "mao_queixo": 0.3 + p.t("leitura_social") * 0.5, "chega_perto": 0.4})
		"pede_desculpa":
			return pick({"suspira": 0.8, "duvida": sore, "mao_peito": p.t("perdao") * 0.6, "desvia": 0.5, "olhos_molhados": p.t("sensibilidade") * 0.6})
		"flerte_recusa", "recusa_quarto", "recusa_desculpa", "silencio", "desconversa":
			return pick({"desvia": 0.8, "encolhe": 0.5, "engole": 0.6, "suspira": 0.5, "coca_nuca": 0.4})
		"comemora":
			return pick({"palmas": 0.8, "riso": 1.0, "sorriso": 0.5})
	if rng.randf() < 0.42:
		return pick({"concorda": 1.0, "sorriso": 0.4 + warm, "duvida": 0.2, "encolhe": 0.12, "riso": 0.15 * p.t("humor"), "suspira": p.emo[12] * 0.8})
	return ""


func bystander(p: RefCounted, sp: int, to: int, mv: String) -> String:
	## Quem não está na conversa e ouviu a voz subir.
	var side := r(p, sp, Defs.AFIN) - r(p, to, Defs.AFIN)
	return pick({"recua": p.t("evita_conflito") * 0.9, "testa": p.t("evita_conflito") * 0.5, "desvia": 0.4 * p.t("medo_rejeicao"), "boca_aberta": 0.2 + p.t("fofoca") * 0.9, "riso_preso": p.t("humor") * 0.5 * (1.0 - p.t("empatia")), "espanto": 0.8,
		"cruza": absf(side) * 0.8, "trinca": maxf(0.0, -side) * p.t("lealdade"), "nega": 0.6, "susto": 0.9 if mv in ["grito", "xinga"] else 0.0})


func tick(dt: float) -> void:
	if dt <= 0.0:
		return
	for rm: String in _noise.keys():
		_noise[rm]["t"] -= dt
		if _noise[rm]["t"] <= 0.0:
			_noise.erase(rm)
	for k: int in s.convs:
		var c: Dictionary = s.convs[k]
		if s.now < float(c["t0"]):
			continue
		var l: Dictionary = stage.line_now(c)
		if not l.is_empty() and float(_heard.get(k, -1.0)) < float(l["t"]) and l["mv"] != "escuta":
			_heard[k] = l["t"]
			if s.now - float(l["t"]) < 4.0:
				_line(c, l)
		if c["ok"] and c["inter"] in KISS and not _kissed.has(k) and s.now - float(c["t0"]) > (float(c["t1"]) - float(c["t0"])) * 0.45:
			_kissed[k] = true
			_kiss(c)
	if _heard.size() > 300:
		_heard.clear()
		_kissed.clear()


func _line(c: Dictionary, l: Dictionary) -> void:
	var mv := str(l["mv"])
	var sp: int = l["id"]
	var who: RefCounted = s.cast[sp]
	for o: int in c["who"]:
		if o != sp:
			var p: RefCounted = s.cast[o]
			var direct: bool = o == int(l.get("para", -1))
			if direct or rng.randf() < 0.6:
				do(p, listener(p, sp, mv, c), 1.0 if direct else 0.75)
			if rng.randf() < 0.8:
				_eyes[o] = {"at": sp, "t": rng.randf_range(1.6, 4.0), "off": Vector3.ZERO}
	# quem mente se entrega um pouco, a não ser que seja bom nisso
	if mv == "mente" and rng.randf() < 0.75 - who.t("autocontrole") * 0.6:
		do(who, pick({"coca_nuca": 1.0, "desvia": 1.0, "engole": 0.8}), 0.8)
	elif mv in ["pede_desculpa", "segredo", "lamenta"] and rng.randf() < 0.4:
		do(who, pick({"desvia": 1.0, "suspira": 0.8, "olhos_molhados": who.emo[1]}), 0.8)
	if mv in LOUD:
		var at: Vector3 = s.pos_at(who)
		_noise[c["room"]] = {"who": sp, "to": int(l.get("para", -1)), "t": rng.randf_range(3.0, 6.0)}
		for o: int in s.inside:
			var p: RefCounted = s.cast[o]
			if o in c["who"] or p.act.get("id", "") in ["dormir", "banho", "ducha", "passar_mal"]:
				continue
			var d: float = s.pos_at(p).distance_to(at)
			if d > 9.0 or p.room != c["room"] and d > 5.0:
				continue
			_eyes[o] = {"at": sp, "t": rng.randf_range(2.5, 6.0), "off": Vector3.ZERO, "wait": delay(p, d)}
			if rng.randf() < 0.75:
				do(p, bystander(p, sp, int(l.get("para", -1)), mv), clampf(1.1 - d * 0.07, 0.4, 1.0), d)


func _kiss(c: Dictionary) -> void:
	## Beijo na frente dos outros: torcida, constrangimento e ciúme na mesma sala.
	var at: Vector3 = s.pos_at(s.cast[c["a"]])
	for o: int in s.inside:
		var p: RefCounted = s.cast[o]
		if o in c["who"] or p.room != c["room"] or p.act.get("id", "") == "dormir":
			continue
		var d: float = s.pos_at(p).distance_to(at)
		if d > 8.0:
			continue
		var hurt: float = maxf(r(p, c["a"], Defs.ATRA), r(p, c["b"], Defs.ATRA)) + (1.0 if p.partner in [c["a"], c["b"]] else 0.0)
		_eyes[o] = {"at": c["a"], "t": rng.randf_range(1.5, 4.5), "off": Vector3.ZERO, "wait": delay(p, d)}
		do(p, pick({"trinca": hurt * 1.6, "olhos_molhados": hurt * 1.2, "desvia": 0.4 + hurt, "boca_aberta": 0.6 + p.t("fofoca") * 0.6, "palmas": maxf(0.0, r(p, c["a"], Defs.AFIN)) * p.t("extroversao") * 1.6, "riso_preso": 0.6, "sorriso": 0.5}), 1.0, d)


func on_event(e: Dictionary) -> void:
	if e.d.has("marco") and e.quem.size() >= 2:
		var a: RefCounted = s.cast[e.quem[0]]
		var b: RefCounted = s.cast[e.quem[1]]
		match e.d.marco:
			"chance":
				do(a, "engole", 0.75)
				do(b, "concorda" if b.t("perdao") > 0.5 else "duvida")
			"reparo", "troca":
				do(a, "sorriso", 0.7)
				do(b, "mao_peito" if b.t("apego") > 0.56 else "sorriso", 0.95)
			"recaida":
				do(b, "recua" if b.t("evita_conflito") > 0.5 else "trinca")
	## Choque coletivo.
	if e["tipo"] in ["agressao", "bebida_cara", "expulsao"]:
		for o: int in s.inside:
			var p: RefCounted = s.cast[o]
			if (p.room == e["sala"] or e["tipo"] == "expulsao") and not o == int(e["quem"][0]):
				do(p, pick({"susto": 1.2, "boca_aberta": 1.0, "testa": 0.5, "recua": 0.6}), 1.1)


func on_act(i: Dictionary) -> void:
	## Alguém fez uma coisa fora do comum: cada um que viu reage do seu jeito, no seu tempo, e olha.
	var who: RefCounted = s.cast[i["quem"]]
	var at: Vector3 = s.pos_at(who)
	for o: int in s.inside:
		var p: RefCounted = s.cast[o]
		if o == i["quem"] or p.act.get("id", "") in ["dormir", "cochilar", "banho", "ducha", "passar_mal", "banheiro"]:
			continue
		var d: float = s.pos_at(p).distance_to(at)
		var near: bool = p.room == i["sala"] and d < 9.0
		if o == int(i["alvo"]):
			var k := str(i["reage"])
			do(p, k if k != "" and (i["ok"] or k == "susto") else s.acts.react_kind(i["tom"], 0.6 if i["ok"] else -0.6), 1.05)
			_eyes[o] = {"at": i["quem"], "t": rng.randf_range(2.0, 5.0), "off": Vector3.ZERO}
			continue
		if int(i["susto"]) > 0 and near:
			do(p, "susto", clampf(1.2 - d * 0.08, 0.4, 1.1), d)
		if i["reac"].has(o):
			do(p, i["reac"][o], clampf(1.1 - d * 0.05, 0.5, 1.0), d)
		if near and p.conv < 0 or i["reac"].has(o) or i["alto"] and d < 11.0:
			if rng.randf() < 0.85:
				_eyes[o] = {"at": i["quem"], "t": rng.randf_range(1.6, 5.5), "off": Vector3.ZERO, "wait": delay(p, d)}


func on_spoke(l: Dictionary) -> void:
	## Frase solta: quem está perto olha para quem falou.
	var who: RefCounted = s.cast[l["id"]]
	for o: int in s.inside:
		var p: RefCounted = s.cast[o]
		if o == l["id"] or p.conv >= 0 or p.room != who.room or p.act.get("id", "") in ["dormir", "cochilar", "banho", "ducha"]:
			continue
		if rng.randf() < 0.7:
			_eyes[o] = {"at": l["id"], "t": rng.randf_range(1.2, 3.2), "off": Vector3.ZERO, "wait": delay(p, s.pos_at(p).distance_to(s.pos_at(who)))}


# ------------------------------------------------------------------ rosto e olhar

const SOUR := ["raiva", "frustracao", "desconfianca", "tristeza", "medo", "vergonha", "culpa", "estresse", "ansiedade", "solidao"]


func mood(p: RefCounted, st: Dictionary) -> void:
	## Na conversa, a fala do momento pesa mais no rosto do que o humor do dia. Quem tem motivo e controle põe uma cara
	## por cima da outra: a de baixo vai em `hidden` e escapa de vez em quando (avatar_emotion.leak).
	if p.conv < 0 or not s.convs.has(p.conv):
		_watch(p, st)
		return
	var c: Dictionary = s.convs[p.conv]
	var l: Dictionary = stage.line_now(c)
	if l.is_empty():
		_mask(p, st, c["b"] if p.id == c["a"] else c["a"])
		return
	var mv := str(l["mv"])
	var who: int = l["id"]
	var to_me: bool = int(l.get("para", -1)) == p.id
	if who == p.id:
		var other: int = c["b"] if p.id == c["a"] else c["a"]
		if mv == "ironia" or mv == "provocacao" and p.t("humor") > 0.5:
			_wear(st, "sarcasmo", 0.65 + 0.35 * p.t("humor"))
			return
		if mv in ["elogio", "agradece", "piada", "riso", "promete"] and r(p, other, Defs.RESS) + r(p, other, Defs.RIVA) > 0.45:
			# elogia quem não suporta: a boca sorri sozinha
			_hide(p, st, "desprezo" if p.t("orgulho") > 0.55 else "raiva", 0.4 + r(p, other, Defs.RESS) * 0.6)
			_wear(st, "sorriso_forcado", 0.8)
			return
		if FACE.has(mv):
			var f: Array = FACE[mv]
			var w := float(f[1]) * (0.6 + 0.5 * force(p))
			var id: String = "sorriso_genuino" if f[0] == "felicidade" and r(p, other, Defs.AFIN) > 0.35 else f[0]
			if w > float(st["emo_w"]) or st["emotion"] != f[0]:
				_wear(st, id, clampf(maxf(w, float(st["emo_w"]) * 0.6), 0.0, 1.0))
		else:
			_mask(p, st, other)
		return
	var since: float = s.now - float(l["t"])
	if mv in HOSTILE and to_me:
		var e := "medo" if r(p, who, Defs.MEDO) > 0.4 else ("raiva" if p.t("agressividade") + p.emo[3] > 0.7 else ("tristeza" if p.t("sensibilidade") > 0.6 else "frustracao"))
		if p.t("autocontrole") > 0.62 or p.t("humor") > 0.72:
			# não dá o gosto: devolve deboche ou cara de paisagem, e o resto escapa
			_hide(p, st, e, 0.75)
			_wear(st, "sarcasmo" if p.t("humor") > 0.55 else "neutro", 0.6)
		else:
			_wear(st, e, maxf(float(st["emo_w"]), 0.6))
	elif mv in ["fofoca", "segredo", "reage_segredo", "comemora"] and since < 1.3 and p.t("fofoca") + p.emo[14] * 0.4 > 0.35:
		_wear(st, "surpresa", 0.45 + 0.4 * force(p))
	elif mv in ["flerte", "chamego", "chama_quarto"] and to_me:
		if r(p, who, Defs.ATRA) < 0.22:
			_wear(st, "constrangimento", 0.75)
		else:
			_wear(st, "sorriso_genuino", 0.55 + 0.3 * r(p, who, Defs.ATRA))
	elif mv in ["piada", "riso", "elogio"]:
		var sore := r(p, who, Defs.RESS) + r(p, who, Defs.RIVA) * 0.7 - r(p, who, Defs.AFIN) * 0.5
		if sore > 0.25:
			_hide(p, st, "desprezo", 0.35 + 0.5 * sore)
			_wear(st, "sorriso_forcado", 0.75)
		elif r(p, who, Defs.AFIN) > 0.2:
			_wear(st, "sorriso_genuino", 0.55 + 0.35 * force(p))
		else:
			_mask(p, st, who)
	else:
		_mask(p, st, who)


func _wear(st: Dictionary, e: String, w: float) -> void:
	st["emotion"] = e
	st["emo_w"] = clampf(w, 0.0, 1.0)


func _hide(p: RefCounted, st: Dictionary, e: String, w: float) -> void:
	st["hidden"] = e
	st["hidden_w"] = clampf(w * (0.7 + 0.5 * p.t("sensibilidade")), 0.0, 1.0)


## De bem com todo mundo por fora: quem se controla (ou precisa agradar) segura o que sente na frente do outro.
func _mask(p: RefCounted, st: Dictionary, other: int) -> void:
	var w := float(st["emo_w"])
	if not st["emotion"] in SOUR or w < 0.25 or r(p, other, Defs.CONF) > 0.55:
		return
	var hold: float = p.t("autocontrole") * 0.7 + p.t("nec_aprovacao") * 0.35 - p.t("sinceridade") * 0.3 - p.drunk * 0.4 - maxf(0.0, w - 0.75)
	if hold < 0.36:
		return
	_hide(p, st, st["emotion"], w)
	if p.t("nec_aprovacao") + r(p, other, Defs.AFIN) * 0.4 > 0.55:
		_wear(st, "sorriso_forcado", 0.45 + 0.3 * hold)
	else:
		st["emo_w"] = w * 0.3


## Fora da conversa, quem vê o par (ou a paixão) de papo com outro sente ciúme; quem vê um rival em alta, inveja.
func _watch(p: RefCounted, st: Dictionary) -> void:
	var q: Dictionary = _social.get(p.id, {})
	if q.is_empty() or s.now >= float(q["t"]) or s.now < float(q["t"]) - 5.0:
		q = {"t": s.now + rng.randf_range(0.6, 1.4), "e": "", "w": 0.0}
		if not p.act.get("id", "") in ["dormir", "cochilar"]:
			for k: int in s.convs:
				var c: Dictionary = s.convs[k]
				if c["room"] != p.room or s.now < float(c["t0"]) or p.id in c["who"]:
					continue
				var warm: bool = str(Defs.db().inter_by[c["inter"]]["cat"]) != "conflito" and c["ok"]
				for o: int in c["who"]:
					var hot := (0.55 if p.partner == o else 0.0) + r(p, o, Defs.ATRA) * 0.6 + r(p, o, Defs.CIUM) * 0.7
					var jeal: float = hot * (0.35 + p.t("ciume")) if warm else 0.0
					var envy: float = r(p, o, Defs.RIVA) * (0.3 + 0.7 * p.t("inseguranca")) if warm else 0.0
					if maxf(jeal, envy) > maxf(0.32, float(q["w"])):
						q["e"] = "ciume" if jeal >= envy else "inveja"
						q["w"] = clampf(maxf(jeal, envy), 0.0, 0.95)
		_social[p.id] = q
	if q["e"] == "" or float(q["w"]) < float(st["emo_w"]) * 0.8:
		return
	if p.t("autocontrole") > 0.6:
		_hide(p, st, q["e"], q["w"])
	else:
		_wear(st, q["e"], q["w"])


func gaze(p: RefCounted, dt: float) -> Vector3:
	## Para onde a pessoa olha agora. INF deixa o animador decidir.
	var g: Dictionary = _eyes.get(p.id, {})
	if not g.is_empty() and g.has("wait"):
		g["wait"] -= dt
		if float(g["wait"]) <= 0.0:
			g.erase("wait")
		return Vector3.INF
	if not g.is_empty():
		g["t"] -= dt
		if float(g["t"]) <= 0.0:
			g = {}
	if g.is_empty():
		g = _next(p)
		_eyes[p.id] = g
	if g["at"] == -1:
		return Vector3.INF
	var q: Node3D = avatars.get(g["at"])
	if q == null or not is_instance_valid(q) or not s.cast[g["at"]].in_house():
		return Vector3.INF
	# olhos passeiam entre os olhos e a boca de quem fala
	return q.head_pos() + (g["off"] as Vector3)


func _next(p: RefCounted) -> Dictionary:
	var c: Dictionary = s.convs.get(p.conv, {}) if p.conv >= 0 else {}
	if not c.is_empty() and s.now >= float(c["t0"]):
		var sp: int = stage.speaker(c)
		var other: int = sp if sp != p.id and sp >= 0 else (c["b"] if p.id == c["a"] else c["a"])
		if c["who"].size() > 2 and rng.randf() < 0.3:
			other = c["who"][rng.randi() % c["who"].size()]
		if other == p.id:
			return {"at": -1, "t": 0.6, "off": Vector3.ZERO}
		var shy: float = (1.0 - p.t("autoconfianca")) * 0.35 + p.emo[5] * 0.4 + p.emo[6] * 0.3
		var hot: float = r(p, other, Defs.ATRA) * 0.3 + (0.4 if p.emo[3] > 0.45 else 0.0)
		var talking: bool = sp == p.id
		var avert := clampf((0.36 if talking else 0.2) + shy - hot, 0.05, 0.75)
		if rng.randf() < avert:
			# desvia: pensa no que dizer, foge do olhar
			return {"at": other, "t": rng.randf_range(0.5, 1.5), "off": Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.75, 0.1), rng.randf_range(-0.7, 0.7))}
		return {"at": other, "t": rng.randf_range(1.4, 4.2) * (1.0 + hot), "off": Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.07, 0.02), 0.0)}
	var al := int(p.act.get("alvo", -1)) if str(p.act.get("id", "")) in ["livre", "cena"] else -1
	if al >= 0 and al != p.id and s.cast[al].in_house() and rng.randf() < 0.85:
		return {"at": al, "t": rng.randf_range(1.2, 3.6), "off": Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.06, 0.02), 0.0)}
	if _noise.has(p.room) and _noise[p.room]["who"] != p.id:
		return {"at": _noise[p.room]["who"] if rng.randf() < 0.6 or _noise[p.room]["to"] < 0 else _noise[p.room]["to"], "t": rng.randf_range(1.5, 3.5), "off": Vector3.ZERO}
	if p.act.get("id", "") in ["dormir", "cochilar", "banho", "ducha", "passar_mal", "escovar"] or not p.trip.is_empty() and rng.randf() < 0.6:
		return {"at": -1, "t": 2.0, "off": Vector3.ZERO}
	# olhar roubado: quem atrai, quem incomoda, quem passa
	var best := -1
	var bv := 0.42
	for o: int in s.inside:
		if o == p.id or s.cast[o].room != p.room:
			continue
		var d: float = s.pos_at(s.cast[o]).distance_to(s.pos_at(p))
		if d > 7.0:
			continue
		var v: float = r(p, o, Defs.ATRA) * 0.8 + r(p, o, Defs.RESS) * 0.6 + r(p, o, Defs.CIUM) * 0.6 + (0.35 if d < 2.2 else 0.0) + (0.25 if not s.cast[o].trip.is_empty() else 0.0) + rng.randf() * 0.35
		var style: String = s.cast[o].looks.get("proposta", "")
		var interest := 0.0
		match style:
			"passarela": interest = 0.1 + 0.19 * p.t("vaidade")
			"autoral": interest = 0.06 + 0.2 * p.t("flexibilidade")
			"cotidiano": interest = 0.1 if p.looks.get("proposta", "") == style else 0.0
		v += interest * (1.0 - d / 9.0) / (1.0 + maxf(0.0, s.now) / 4320.0)
		if v > bv:
			bv = v
			best = o
	if best >= 0 and rng.randf() < 0.55:
		if _eyes.get(best, {}).get("at", -2) == p.id and rng.randf() < 0.6:
			# foi pego olhando
			do(p, "desvia" if r(p, best, Defs.ATRA) < 0.4 else pick({"cora": 1.0, "sorriso": 1.0, "desvia": 0.6}), 0.7)
			return {"at": -1, "t": 1.6, "off": Vector3.ZERO}
		return {"at": best, "t": rng.randf_range(0.7, 2.2), "off": Vector3.ZERO}
	return {"at": -1, "t": rng.randf_range(1.2, 4.0), "off": Vector3.ZERO}
