extends RefCounted
## Uma pessoa da casa: identidade, personalidade, corpo, emoções, necessidades, relações, memória e crenças.

const Defs = preload("res://scripts/reality/sim/defs.gd")

var id := 0
var nome := ""
var apelido := ""
var sexo := "f"
var idade := 25
var cidade := ""
var uf := ""
var regiao := ""
var profissao := ""
var orientacao := "h"            # h, g, b: por quem sente atração
var bio: Dictionary = {}
var traits: Dictionary = {}
var tv := PackedFloat32Array()   # traços por índice (mesma ordem de Defs.trait_names)
var skills: Dictionary = {}
var voz: Dictionary = {}
var looks: Dictionary = {}
var outfit := "casual"

var emo := PackedFloat32Array()
var emo_base := PackedFloat32Array()
var emo_cause: Array = []        # última causa de cada emoção (texto curto de id)
var needs := PackedFloat32Array()
var rel: Array = []              # por id do outro: PackedFloat32Array(17)
var outreach: Dictionary = {}
var affairs: Dictionary = {}
var encounters: Dictionary = {}
var ties: Dictionary = {}
var mem: Array = []
var sem: Dictionary = {}         # memória semântica por pessoa: {bom, mau, n, ult}
var know: Dictionary = {}        # id da informação -> {c, f, abs}
var belief_vote: Dictionary = {} # quem -> alvo que eu acho que a pessoa quer votar
var belief_pop := PackedFloat32Array()   # quanto acho que o público gosta de cada um (0..1)
var belief_threat := PackedFloat32Array()
var goals: Array = []
var strat := "individual"
var strat_w: Dictionary = {}
var vote_target := -1
var vote_why := ""
var promises: Array = []         # {a: quem, tipo, abs}
var ally := -1                   # índice da aliança
var ally_abs := -99999.0
var partner := -1                # casal
var taken := false               # compromisso lá fora
var kissed: Dictionary = {}

var status := "casa"
var out_day := -1
var place := 0
var room := ""
var night_with := -1          # com quem dividiu a cama nesta noite
var bedroom := "A"
var bed := -1
var slot := -1
var loc := Vector3.ZERO
var yaw := 0.0
var act: Dictionary = {}         # {id, ate, nome}
var trip: Dictionary = {}        # {de, para, t0, t1}
var conv := -1
var next := 0.0                  # abs da próxima decisão
var last_upd := 0.0
var fala := ""
var fala_ate := 0.0
var drunk := 0.0
var toler := 0.5               # aguenta bebida: 0 = fica alto com um copo
var hang := 0.0                # ressaca do dia
var smoker := false
var nic := 1.0                 # 1 = satisfeito, 0 = subindo pelas paredes
var peak := 0.0                # quão bêbado chegou a ficar na noite
var tan := 0.0                 # bronzeado ganho na casa (0..1)
var burn := 0.0                # queimadura de sol (0..1), some em dois ou três dias
var fit := 0.0                 # treino acumulado; muda força, fôlego e, aos poucos, o corpo
var fit_seen := 0.0            # quanto disso já aparece no corpo
var habits: Dictionary = {}
var look_rev := 0              # aparência mudou: o corpo na tela precisa ser refeito
var thermal: Dictionary = {}
var sweat := 0.0
var fatigue := 0.0               # desgaste do confinamento
var is_player := false
var auto := true                 # a IA decide (o jogador desliga)
var st: Dictionary = {}          # estatísticas
var hist: Array = []             # resumo diário {d, pop, hum, estr}
var log: Array = []              # decisões recentes (depuração)
var talked: Dictionary = {}      # minutos conversados por pessoa
var today: Dictionary = {}       # minutos hoje por pessoa
var recent: Dictionary = {}      # interação*64+pessoa -> última vez
var told: Dictionary = {}        # informação*64+pessoa já contada
var limits: Dictionary = {}
var memv: Dictionary = {}        # quem votou em mim e eu ainda não cobrei
var ut := PackedFloat32Array()   # parte fixa (traços) da vontade de cada interação
var rt := PackedFloat32Array()   # parte fixa da aceitação
var busy := false                # em cerimônia, prova ou fora de alcance


func goal(tipo: String, alvo: int, inter: String, w: float, now: float, com := -1) -> void:
	for g: Dictionary in goals:
		if g["tipo"] == tipo and g["alvo"] == alvo:
			g["w"] = maxf(g["w"], w)
			g["inter"] = inter
			g["com"] = com
			g["abs"] = now
			return
	goals.append({"tipo": tipo, "alvo": alvo, "inter": inter, "w": w, "abs": now, "com": com})


func init_state(n: int) -> void:
	refresh_traits()
	emo.resize(Defs.EMO.size())
	emo_base.resize(Defs.EMO.size())
	emo_cause.resize(Defs.EMO.size())
	emo_cause.fill("")
	needs.resize(Defs.NEED.size())
	needs.fill(0.8)
	refresh_baseline()
	for i in emo.size():
		emo[i] = emo_base[i]
	belief_pop.resize(n)
	belief_pop.fill(0.5)
	belief_threat.resize(n)
	belief_threat.fill(0.3)
	st = {"votos_recebidos": 0, "votos_dados": [], "provas": 0, "vitorias": 0, "lider": 0, "imune": 0, "paredoes": 0, "conversas": 0, "conflitos": 0, "pazes": 0,
		"festas": 0, "beijos": 0, "confess": 0, "exposicao": 0.0, "min_conversa": 0.0, "aliancas": 0, "trocas_grupo": 0, "mentiras": 0, "promessas_quebradas": 0,
		"seguidores": int(800 + 9000 * pow(t("nec_atencao"), 3.0)), "estrategias": [], "castigos": 0, "dias": 0}


func t(k: String) -> float:
	var v := float(traits.get(k, 0.5))
	if drunk > 0.15:
		# a bebida solta o freio: menos controle, mais impulso, mais verdade, mais barulho
		match k:
			"autocontrole": v *= 1.0 - 0.55 * drunk
			"impulsividade": v += (1.0 - v) * 0.45 * drunk
			"honestidade", "extroversao", "vulnerabilidade": v += (1.0 - v) * 0.28 * drunk
			"leitura_social": v *= 1.0 - 0.4 * drunk
	if smoker and nic < 0.25 and k == "autocontrole":
		v -= 0.12
	return v


func emo_v(k: String) -> float:
	var i := Defs.EMO.find(k)
	return emo[i] if i >= 0 else 0.0


func need_v(k: String) -> float:
	return needs[Defs.NEED.find(k)]


func in_house() -> bool:
	return status == "casa"


func feel(i: int, amount: float, cause := "") -> void:
	## Empurra uma emoção. Sensibilidade amplifica o que dói; autocontrole e resistência seguram raiva e estresse.
	if amount > 0.0:
		var g := 1.0
		match i:
			1, 5, 10, 11: g = 0.6 + 0.8 * t("sensibilidade")
			2, 4: g = 0.55 + 0.9 * t("inseguranca")
			3, 9: g = 1.35 - 0.8 * t("autocontrole") + 0.3 * t("impulsividade") - 0.2 * t("tol_frustracao") + fatigue * 0.35
			16: g = 1.3 - 0.8 * t("res_pressao") + fatigue * 0.3
			14: g = 0.7 + 0.6 * t("leitura_social")
		amount *= g * (1.0 - emo[i] * 0.55)
		if cause != "" and amount > 0.04:
			emo_cause[i] = cause
	emo[i] = clampf(emo[i] + amount, 0.0, 1.0)


func radd(b: int, i: int, d: float) -> void:
	var r: PackedFloat32Array = rel[b]
	if d > 0.0:
		d *= 1.0 - maxf(r[i], 0.0) * 0.75
	elif i != Defs.AFIN:
		d *= 0.35 + r[i] * 0.9
	r[i] = clampf(r[i] + d, -1.0 if i == Defs.AFIN else 0.0, 1.0)
	rel[b] = r


func emotion() -> String:
	## Emoção dominante em relação ao normal da pessoa.
	var best := -1
	var bv := 0.13
	for i in emo.size():
		var v := emo[i] - emo_base[i] * 0.8
		if i == 11 or i == 14 or i == 18:
			v *= 0.7
		if v > bv:
			bv = v
			best = i
	return "neutro" if best < 0 else Defs.EMO[best]


func emo_level() -> float:
	var e := emotion()
	return 0.0 if e == "neutro" else clampf(emo_v(e) * 1.3, 0.2, 1.0)


func mood() -> float:
	return clampf(emo[0] + emo[17] * 0.5 + emo[15] * 0.3 + emo[13] * 0.3 - emo[1] - emo[3] * 0.7 - emo[16] * 0.5 - emo[9] * 0.4 - emo[2] * 0.3, -1.0, 1.0)


func to_dict() -> Dictionary:
	var d := {}
	for p: Dictionary in get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not p["name"] in ["tv", "ut", "rt"]:
			d[p["name"]] = _enc(get(p["name"]))
	return d


static func _enc(v: Variant) -> Variant:
	if v is PackedFloat32Array:
		var a: Array = []
		for x: float in v:
			a.append(snappedf(x, 0.00001))
		return {"__f": a}
	if v is Vector3:
		return {"__v": [v.x, v.y, v.z]}
	if v is Color:
		return {"__c": v.to_html()}
	if v is Array:
		return (v as Array).map(_enc)
	if v is Dictionary:
		var o := {}
		var intk := false
		for k: Variant in v:
			if k is int:
				intk = true
			o[str(k)] = _enc(v[k])
		if intk:
			o["__ik"] = true
		return o
	return v


static func dec(v: Variant) -> Variant:
	if v is Array:
		return (v as Array).map(dec)
	if v is Dictionary:
		if v.has("__f"):
			return PackedFloat32Array(v["__f"])
		if v.has("__v"):
			return Vector3(v["__v"][0], v["__v"][1], v["__v"][2])
		if v.has("__c"):
			return Color.html(v["__c"])
		var ik: bool = v.has("__ik")
		var o := {}
		for k: String in v:
			if k != "__ik":
				o[int(k) if ik else k] = dec(v[k])
		return o
	if v is float and v == floorf(v) and absf(v) < 1e9:
		return int(v)      # o JSON só tem float; os campos tipados convertem de volta
	return v


func from_dict(d: Dictionary) -> void:
	for k: String in d:
		var v: Variant = dec(d[k])
		if get(k) is float and v is int:
			v = float(v)
		set(k, v)
	refresh_traits()


func refresh_traits() -> void:
	var db: RefCounted = Defs.db()
	tv.resize(db.trait_names.size())
	for i in tv.size():
		tv[i] = float(traits.get(db.trait_names[i], 0.5))
	ut = db.trait_part(self, "util")
	rt = db.trait_part(self, "rec")


func refresh_baseline() -> void:
	var db: RefCounted = Defs.db()
	var b := {"felicidade": 0.3 - 0.15 * t("inseguranca") + 0.1 * t("humor"), "ansiedade": 0.05 + 0.25 * t("inseguranca"), "tristeza": 0.03 + 0.08 * t("sensibilidade"),
		"raiva": 0.01 + 0.06 * t("agressividade"), "orgulho": 0.08 + 0.15 * t("orgulho"), "esperanca": 0.25, "desconfianca": 0.06 + 0.12 * t("int_estrategica"),
		"estresse": 0.05 + 0.12 * (1.0 - t("res_pressao")), "tedio": 0.05, "entusiasmo": 0.15 * t("extroversao")}
	for k: String in b:
		emo_base[db.eix[k]] = b[k]
