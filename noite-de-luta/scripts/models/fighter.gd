class_name Fighter
extends RefCounted
## Lutador. Atributos de 1 a 100 em três grupos (em pé, luta agarrada, físico e mental), como os
## atributos de ringue do LEATHER, só que para o MMA. O "nível" é um resumo para a interface: o
## motor de luta usa os atributos, nunca o nível.

const ATTRS: Array[String] = [
	"maos", "chutes", "potencia", "clinch", "movimentacao", "defesa",
	"queda", "def_queda", "por_cima", "por_baixo", "finalizacao", "def_finalizacao",
	"forca", "velocidade", "cardio", "queixo", "coracao", "qi",
]
const ATTR_NAMES := {
	"maos": "Mãos", "chutes": "Chutes", "potencia": "Potência", "clinch": "Clinch",
	"movimentacao": "Movimentação", "defesa": "Defesa em pé",
	"queda": "Quedas", "def_queda": "Defesa de queda", "por_cima": "Jogo por cima",
	"por_baixo": "Jogo por baixo", "finalizacao": "Finalização", "def_finalizacao": "Defesa de finalização",
	"forca": "Força", "velocidade": "Velocidade", "cardio": "Cardio", "queixo": "Queixo",
	"coracao": "Coração", "qi": "QI de luta",
}
const ATTR_HELP := {
	"maos": "Socos: precisão e técnica do jab ao cruzado.",
	"chutes": "Chutes baixos, no corpo e na cabeça.",
	"potencia": "O quanto cada golpe machuca. Nocaute vem daqui.",
	"clinch": "Joelhadas, cotoveladas e controle agarrado em pé, na grade.",
	"movimentacao": "Controle da distância, entrar e sair, cortar o octógono.",
	"defesa": "Bloquear, esquivar e não ficar parado na frente.",
	"queda": "Levar a luta para o chão.",
	"def_queda": "Ficar em pé quando o outro tenta derrubar.",
	"por_cima": "Passar a guarda, controlar e bater por cima (ground and pound).",
	"por_baixo": "Raspar, levantar e se defender de costas no chão.",
	"finalizacao": "Chaves e estrangulamentos.",
	"def_finalizacao": "Sair das chaves e estrangulamentos.",
	"forca": "Força no clinch, nas quedas e no chão.",
	"velocidade": "Mãos e pés rápidos: chega antes e reage antes.",
	"cardio": "Fôlego para manter o ritmo até o último round.",
	"queixo": "Aguentar golpes sem apagar.",
	"coracao": "Voltar depois de ser balançado, segurar o ritmo na adversidade.",
	"qi": "Seguir o plano, ler o adversário e ajustar.",
}
const GROUPS := [
	["Em pé", ["maos", "chutes", "potencia", "clinch", "movimentacao", "defesa"]],
	["Luta agarrada", ["queda", "def_queda", "por_cima", "por_baixo", "finalizacao", "def_finalizacao"]],
	["Físico e mental", ["forca", "velocidade", "cardio", "queixo", "coracao", "qi"]],
]
const STRIKING := ["maos", "chutes", "potencia", "clinch", "movimentacao", "defesa"]
const WRESTLING := ["queda", "def_queda", "por_cima"]
const BJJ := ["por_baixo", "finalizacao", "def_finalizacao"]
const PHYSICAL := ["forca", "velocidade", "cardio", "queixo", "coracao", "qi"]

var id: int = -1
var first: String = ""
var last: String = ""
var nickname: String = ""
## China e Coreia: sobrenome antes do nome na exibição ("Zhang Wei").
var family_first: bool = false
var sex: String = "m"
var nation: String = "BRA"
var city: String = ""
var eth: int = 1
var face_seed: int = 0
var look: Dictionary = {}
## Visual de antes da primeira edição no editor (tela "look"), para o botão Original. Vazio = nunca editado.
var look0: Dictionary = {}
## Só cópias temporárias da reprise. Nunca entram na ficha nem no save do atleta.
var replay_look: Dictionary = {}
var replay_kit: Dictionary = {}
var birth_year: int = 2000
var birth_month: int = 1
var height_cm: int = 178
var reach_cm: int = 180
var southpaw: bool = false
var natural_kg: float = 75.0
var division: String = "M70"
var base: String = "mma"
## Segunda arte que ele treinou para completar o jogo ("" = só a de base). Ver Styles.
var base2: String = ""
var attrs: Dictionary = {}
## Teto de nível (escondido): só o olheiro dá uma ideia dele.
var potential: float = 60.0
var peak_age: int = 29
var team_id: int = -1
## Contrato com a equipe: fatia da bolsa que fica com a equipe e lutas restantes.
var contract: Dictionary = {}
var record: Dictionary = {"w": 0, "l": 0, "d": 0, "nc": 0, "ko_w": 0, "sub_w": 0, "dec_w": 0, "ko_l": 0, "sub_l": 0, "dec_l": 0}
var amateur: Dictionary = {"w": 0, "l": 0}
## Lutas profissionais (só acrescenta): {week, opp, opp_name, res (V/D/E/SR), method, detail, round, time, event, title, tier}
var history: Array = []
## Rating público (tipo Elo), só de resultados e adversários: dele sai o ranking.
var rating: float = 1200.0
var streak: int = 0
var last_fight_week: int = -999
## Como ele chegou à primeira luta dentro do jogo: semana da última luta de antes e a sequência
## que trazia (ver PastFights). -999 = ainda não lutou no jogo (ou save antigo).
var pre_week: int = -999
## Dom raro (ver Bio e data/world/bio.json → gifts). "" = não tem.
var gift: String = ""
## Caminho até o MMA ("selecao:2", "estadio:1", "tardio:0"...; ver Trajetoria). "" = save antigo
## (a Trajetoria deduz um caminho só para o texto).
var path: String = ""
var pre_streak: int = 0
## Condição física (0–100): cai com a luta e o treino pesado, volta com descanso.
var condition: float = 100.0
## Lesão em curso: {name, weeks}. Vazio = saudável.
var injury: Dictionary = {}
## Suspensão médica depois de nocaute (semanas).
var suspension: int = 0
var popularity: float = 10.0
## Dano acumulado na carreira (cabeça): o queixo cai com ele.
var wear: float = 0.0
var retired: bool = false
## Semana em que se aposentou (Hall da Fama e limpeza do save).
var retired_week: int = -1
var titles_won: int = 0
var title_defenses: int = 0
## Treino: foco e intensidade (0 leve, 1 normal, 2 pesado).
var training: Dictionary = {"focus": "equilibrado", "intensity": 1}
## Luta marcada (id da luta) ou -1.
var bout_id: int = -1
## Semana em que pode desafiar alguém acima de novo (perder atrasa os desafios).
var challenge_lock: int = -999
## Treino acumulado ainda não convertido em ponto de atributo.
var progress: Dictionary = {}
## Personalidade: dois traços (ver Persona).
var traits: Array = []
## Números da carreira (ver CareerStats): totais de golpes, quedas, finalizações e tempo.
var stats: Dictionary = {}
## Curva do nível: uma marcação a cada `CareerStats.SAMPLE_WEEKS`, a primeira na semana `curve_w0`.
var curve: Array = []
var curve_w0: int = 0
## Marcos da carreira já alcançados: [[chave, semana], ...].
var marks: Array = []
## Fotos dos atributos de meses atrás (só equipe do jogador e seguidos): [{w, a}].
var snaps: Array = []
## Moral (0–100): como ele está com a carreira e com a equipe. Ver Morale.
var morale: float = 60.0
## O que mexeu com a moral nas últimas semanas (só equipe do jogador e seguidos): [[semana, variação, motivo]].
var mood_log: Array = []
## Conversa com o lutador: semana da última, promessa em aberto {kind, until} e cobrança em curso (semana em que acaba).
var talk_week: int = -999
var promise: Dictionary = {}
## Plano de carreira combinado com o jogador (ver CareerPlan): {g, s, e, w0, d0, r0} e, no fim,
## {res, at}. Vazio para quem não tem.
var plan: Dictionary = {}
var push_until: int = -999
## Quanto a equipe do jogador conhece dele (0–1): fecha a faixa do potencial. Ver Scouting.
var known: float = 0.0
## Camp para a luta marcada: {bout, focus, place, spar, weeks, pts, study, cost, log}. Ver Camp.
var camp: Dictionary = {}
## Aluno da academia (id da equipe) que virou atleta: "cria da casa" assina mais fácil ali.
var from_gym: int = -1
## Saúde (ver Health): semana a partir da qual pode lutar de novo (o descanso da última luta).
var rest_until: int = -999
## Última luta já avisada como "pode marcar a próxima" (ver Health.notify_free).
var free_note: int = -999
## Livro de lesões: [[semana, nome, semanas fora, tratamento]] (últimas 14).
var inj_log: Array = []
## Sequelas que as lesões deixaram: [{p (parte do corpo), w (semana)}].
var sequelae: Array = []
## Recaída em aberto depois de voltar de lesão: {part, until, p}.
var relapse: Dictionary = {}
## Nocautes sofridos (semanas), para o protocolo de concussão.
var ko_log: Array = []
## Até quando um novo nocaute deixa sequela (seguiu o prazo da comissão depois do segundo).
var conc_until: int = -999
## Diário de atributos (ver Evolution): [[semana, atributo, variação, causa]].
var alog: Array = []
## Dieta entre as lutas (ver WeightPlan): "relaxado", "controlado" ou "rigido".
var diet: String = "controlado"
## Antidoping (ver Doping): {left (semanas de suspensão), cases, last: {sub, w, weeks}}.
var dope: Dictionary = {}
## Contrato com organização (ver PromoDeal): {org, n (lutas restantes), tot, show, win, inc, since, bonus}.
var promo: Dictionary = {}
## Imagem pública (-100 vilão a 100 querido) e respeito no meio da luta (0 a 100; -1 = ainda não
## calculado, ver Repute.ensure).
var image: float = 0.0
var respect: float = -1.0
## Golpe característico (ver Signature): chave do golpe, da queda ou da finalização.
var sig: String = ""
## Rivalidades que já esfriaram (ver Rivalry.archive): [{o, n, h, why, since, end, r}].
var rivals_past: Array = []
## Academias por onde passou: [[id da equipe, nome, semana de entrada, semana de saída, motivo]].
var past_teams: Array = []
## Semana em que entrou na equipe atual (-999 = desde antes do jogo).
var team_since: int = -999
## Vida fora do octógono (ver Vida): acontecimentos, família, faixa, rumo depois de parar.
var vida: Dictionary = {}
## Contrato com uma liga rival do UFC (ver Leagues): {o, n, s, pay, why} ou {o, ex, why} depois.
var league: Dictionary = {}
## Dinheiro de quem luta (ver Fortuna): {c, y, cash, big}. Vazio = estimado na primeira vez.
var earn: Dictionary = {}
## Redes sociais (ver Social): {m (multiplicador de seguidores), sp (patrocínio), atrito}.
var social: Dictionary = {}


func display_name() -> String:
	return (last + " " + first) if family_first else (first + " " + last)


## [prenome, sobrenome] com que o jogo conhece o atleta. Trocar o nome na ficha, no editor ou por um pacote não
## muda quem ele é: o corpo, o rosto, o calção e o jeito de lutar dele seguem este.
func root_name() -> Array[String]:
	if vida.has("nome0"):
		var was := String(vida.nome0)
		return [was.get_slice("|", 0), was.get_slice("|", 1)]
	if vida.has("base"):
		var full := String(vida.base)
		var given := full.get_slice(" ", 0)
		return [given, full.substr(given.length() + 1)]
	return [first, last]


## Como o locutor chama: o sobrenome.
func short_name() -> String:
	return last if last != "" else first


func ring_name() -> String:
	if nickname == "":
		return display_name()
	if family_first:
		return "%s “%s” %s" % [last, nickname, first]
	return "%s “%s” %s" % [first, nickname, last]


func stance_name() -> String:
	if vida.has("alterna"):
		return I18n.t("Alternada")
	return I18n.t("Canhota") if southpaw else I18n.t("Ortodoxa")


func is_female() -> bool:
	return sex == "f"


func age(world_year: int, world_month: int) -> int:
	var a := world_year - birth_year
	if world_month < birth_month:
		a -= 1
	return a


func a(key: String) -> float:
	return float(attrs.get(key, 40.0))


func avg(keys: Array) -> float:
	var s := 0.0
	for k: String in keys:
		s += a(k)
	return s / maxf(1.0, keys.size())


## Nível geral (para listas): média ponderada que valoriza o lado mais forte do lutador, como
## se olha um lutador de verdade (um wrestler de elite não é "médio" por chutar mal).
func level() -> int:
	# As mesmas médias de `avg`, na mesma ordem, sem montar listas: o nível é pedido em toda
	# ordenação de ranking, de mercado e de casar lutas.
	var at := attrs
	var d := float(at.get("defesa", 40.0))
	var dq := float(at.get("def_queda", 40.0))
	var df := float(at.get("def_finalizacao", 40.0))
	var q := float(at.get("queixo", 40.0))
	var st := (float(at.get("maos", 40.0)) + float(at.get("chutes", 40.0)) + float(at.get("potencia", 40.0)) + float(at.get("clinch", 40.0)) + float(at.get("movimentacao", 40.0)) + d) / 6.0
	var gr := (float(at.get("queda", 40.0)) + dq + float(at.get("por_cima", 40.0))) / 3.0
	var jj := (float(at.get("por_baixo", 40.0)) + float(at.get("finalizacao", 40.0)) + df) / 3.0
	var ph := (float(at.get("forca", 40.0)) + float(at.get("velocidade", 40.0)) + float(at.get("cardio", 40.0)) + q + float(at.get("coracao", 40.0)) + float(at.get("qi", 40.0))) / 6.0
	var best := maxf(st, maxf(gr, jj))
	var defense := (d + dq + df + q) / 4.0
	return int(round(best * 0.34 + (st + gr + jj) / 3.0 * 0.26 + ph * 0.24 + defense * 0.16))


func record_text() -> String:
	var t := "%d-%d-%d" % [int(record["w"]), int(record["l"]), int(record["d"])]
	if int(record.get("nc", 0)) > 0:
		t += " (%d SR)" % int(record["nc"])
	return t


func fights() -> int:
	return int(record["w"]) + int(record["l"]) + int(record["d"]) + int(record.get("nc", 0))


func is_pro() -> bool:
	return fights() > 0


## Fase da carreira para o mercado: amador, profissional ou veterano.
func stage(world_year: int, world_month: int) -> String:
	if not is_pro():
		return "amador"
	if age(world_year, world_month) >= 34:
		return "veterano"
	return "profissional"


func available() -> bool:
	return not retired and bout_id < 0 and injury.is_empty() and suspension <= 0 and int(dope.get("left", 0)) <= 0


## Estilo de luta lido dos atributos (o que o jogador "deduz" olhando a ficha).
## Estilo de jogo (ver Archetype): "Pressão e volume", "Contra-atacador", "Sprawl and brawl"...
func style_label() -> String:
	return Archetype.name_of(Archetype.of(self))


## Ordem dos números da carreira no save (lista em vez de dicionário: o save agradece).
const STAT_KEYS := ["n", "t", "sl", "sa", "ab", "oa", "td", "ta", "otd", "ota", "sub", "kd", "kdt", "ctrl"]
## Desde a 4.0, o save preserva os acertos medidos na cabeça, no corpo e nas pernas.
## Os 14 totais antigos continuam na mesma ordem quando ainda não há alvos medidos.
const TARGET_KEYS := ["zh", "zb", "zl"]
## Campos de uma luta do histórico, na ordem em que vão para o save (uma lista em vez de um
## dicionário: o histórico é o que mais pesa no arquivo). O que não está aqui vai num dicionário
## no fim da lista.
const HIST_KEYS := ["week", "opp", "opp_name", "res", "method", "detail", "round", "time", "event", "tier", "title", "bout", "st"]


## Até 3.48 a posição 13 era um dicionário opcional. As três chaves
## presentes em toda luta nova passam a ocupar três posições, sem perder
## o ranking do adversário na data da luta nem os campos raros.
const HIST_RESULT := ["opp_rank", "div", "pf"]


static func _pack_hist(h: Dictionary) -> Array:
	var a: Array = []
	for k: String in HIST_KEYS:
		var v: Variant = h.get(k)
		# Depois de um save lido tudo volta como número quebrado: aqui vira inteiro de novo.
		if v is float and k != "st":
			v = int(round(float(v)))
		elif k == "st" and v is Array:
			v = (v as Array).map(func(x: Variant) -> int: return int(round(float(x))))
		a.append(v)
	var compact := h.has_all(HIST_RESULT)
	if compact:
		for k: String in HIST_RESULT:
			a.append(h[k])
	var extra := {}
	for k: String in h:
		if not HIST_KEYS.has(k) and not (compact and HIST_RESULT.has(k)):
			extra[k] = h[k]
	if not extra.is_empty():
		a.append(extra)
	return a


## Aceita o formato novo (lista) e o dos saves antigos (dicionário).
static func _unpack_hist(v: Variant) -> Dictionary:
	if v is Dictionary:
		return v
	var a: Array = v
	var h := {}
	for i in mini(HIST_KEYS.size(), a.size()):
		if a[i] != null:
			h[HIST_KEYS[i]] = a[i]
	var tail := HIST_KEYS.size()
	if a.size() >= tail + HIST_RESULT.size() and a[tail] is not Dictionary:
		for k: String in HIST_RESULT:
			h[k] = a[tail]
			tail += 1
	if a.size() > tail and a[tail] is Dictionary:
		h.merge(a[tail], true)
	return h


## O histórico já convertido para o save. Ele só cresce, então cada luta é convertida uma vez
## (a última é refeita sempre: os números da luta chegam logo depois do resultado). Quem cortar
## ou trocar o histórico precisa esvaziar esta lista.
var _hist_pack: Array = []


func _packed_history() -> Array:
	if _hist_pack.size() >= history.size():
		_hist_pack.resize(maxi(0, history.size() - 1))
	while _hist_pack.size() < history.size():
		_hist_pack.append(_pack_hist(history[_hist_pack.size()]))
	return _hist_pack.duplicate()


## Atributos e progresso do treino viram listas na ordem de `ATTRS` (que só pode ganhar itens no
## fim, nunca mudar de ordem). Atributo inteiro sai sem casa decimal.
func _packed_attrs() -> Array:
	var out: Array = []
	for k: String in ATTRS:
		var x := float(attrs.get(k, 0.0))
		out.append(int(roundf(x)) if is_equal_approx(x, roundf(x)) else snappedf(x, 0.001))
	return out


func _packed_progress() -> Array:
	var out: Array = []
	for k: String in ATTRS:
		var x := float(progress.get(k, 0.0))
		out.append(0 if x == 0.0 else snappedf(x, 0.0001))
	return out


## Aceita a lista do save novo e o dicionário dos saves antigos.
static func _attr_map(v: Variant, keep_zero: bool) -> Dictionary:
	if v is Dictionary:
		return v
	var out := {}
	if v is Array:
		var a: Array = v
		for i in mini(ATTRS.size(), a.size()):
			if keep_zero or float(a[i]) != 0.0:
				out[ATTRS[i]] = float(a[i])
	return out


## Números quebrados com poucas casas no save (o arquivo fica bem menor).
static func _round_map(m: Dictionary, step: float) -> Dictionary:
	var out := {}
	for k: Variant in m:
		var v: Variant = m[k]
		out[k] = snappedf(v, step) if v is float else v
	return out


func to_dict() -> Dictionary:
	# Marcos de antes do jogo (sem data) vão juntos numa linha só; os do jogo, com a semana.
	var old_marks: Array = []
	var new_marks: Array = []
	for mk: Array in marks:
		if int(mk[1]) <= -9000:
			old_marks.append(String(mk[0]))
		else:
			new_marks.append(mk)
	var st: Array = []
	if not stats.is_empty():
		for k: String in STAT_KEYS:
			st.append(int(round(float(stats.get(k, 0)))))
		if stats.has("zh"):
			for k: String in TARGET_KEYS:
				st.append(int(stats.get(k, 0)))
	var d := {
		"id": id, "first": first, "last": last, "nick": nickname, "ff": family_first, "sex": sex, "nation": nation, "city": city,
		"eth": eth, "face": face_seed, "look": _round_map(look, 0.001), "by": birth_year, "bm": birth_month, "h": height_cm,
		"r": reach_cm, "sp": southpaw, "nat_kg": snappedf(natural_kg, 0.01), "div": division, "base": base, "base2": base2, "attrs": _packed_attrs(),
		"pot": snappedf(potential, 0.01), "peak": peak_age, "team": team_id, "contract": contract, "rec": record, "am": amateur,
		"hist": _packed_history(), "rating": snappedf(rating, 0.01), "streak": streak, "last_fw": last_fight_week, "cond": snappedf(condition, 0.01),
		"inj": injury, "susp": suspension, "pop": snappedf(popularity, 0.001), "wear": snappedf(wear, 0.001), "ret": retired, "rw": retired_week, "titles": titles_won,
		"defs": title_defenses, "train": training, "bout": bout_id, "ch_lock": challenge_lock, "prog": _packed_progress(), "traits": traits,
		"st": st, "cv": curve, "cv0": curve_w0, "marks": new_marks, "mk0": ",".join(old_marks), "snaps": snaps, "lk0": look0,
		"mor": snappedf(morale, 0.1),
	}
	# O que quase ninguém tem só entra no save quando existe.
	if gift != "":
		d["gift"] = gift
	if path != "":
		d["tj"] = path
	if pre_week > -900:
		d["pw"] = pre_week
		d["ps"] = pre_streak
	if not mood_log.is_empty():
		d["mlog"] = mood_log
	if talk_week > -900:
		d["talk"] = talk_week
	if not promise.is_empty():
		d["prom"] = promise
	if not plan.is_empty():
		d["plan"] = plan
	if push_until > -900:
		d["push"] = push_until
	if known > 0.0:
		d["known"] = snappedf(known, 0.01)
	if not camp.is_empty():
		d["camp"] = camp
	if from_gym >= 0:
		d["fg"] = from_gym
	if rest_until > -900:
		d["rst"] = rest_until
	if free_note > -900:
		d["fn"] = free_note
	if not inj_log.is_empty():
		d["ilog"] = inj_log
	if not sequelae.is_empty():
		d["seqs"] = sequelae
	if not relapse.is_empty():
		d["rel"] = relapse
	if not ko_log.is_empty():
		d["kol"] = ko_log
	if conc_until > -900:
		d["conc"] = conc_until
	if not alog.is_empty():
		d["alog"] = alog
	if diet != "controlado":
		d["diet"] = diet
	if not dope.is_empty():
		d["dope"] = dope
	if not promo.is_empty():
		d["promo"] = promo
	if respect >= 0.0:
		d["img"] = snappedf(image, 0.1)
		d["resp"] = snappedf(respect, 0.1)
	if sig != "":
		d["sig"] = sig
	if not rivals_past.is_empty():
		d["rpast"] = rivals_past
	if not past_teams.is_empty():
		d["pteams"] = past_teams
	if team_since > -900:
		d["tsince"] = team_since
	if not vida.is_empty():
		d["vida"] = vida
	if not league.is_empty():
		d["lg"] = league
	if not earn.is_empty():
		d["earn"] = earn
	if not social.is_empty():
		d["soc"] = social
	return d


static func from_dict(d: Dictionary) -> Fighter:
	var f := Fighter.new()
	f.id = int(d["id"])
	f.first = String(d.get("first", ""))
	f.last = String(d.get("last", ""))
	f.nickname = String(d.get("nick", ""))
	f.family_first = bool(d.get("ff", false))
	f.sex = String(d.get("sex", "m"))
	f.nation = String(d.get("nation", "BRA"))
	f.city = String(d.get("city", ""))
	f.eth = int(d.get("eth", 1))
	f.face_seed = int(d.get("face", 0))
	f.look = d.get("look", {})
	f.look0 = d.get("lk0", {})
	f.birth_year = int(d.get("by", 2000))
	f.birth_month = int(d.get("bm", 1))
	f.height_cm = int(d.get("h", 178))
	f.reach_cm = int(d.get("r", 180))
	f.southpaw = bool(d.get("sp", false))
	f.natural_kg = float(d.get("nat_kg", 75.0))
	f.division = String(d.get("div", "M70"))
	f.base = String(d.get("base", "mma"))
	f.base2 = String(d.get("base2", ""))
	f.attrs = _attr_map(d.get("attrs", {}), true)
	f.potential = float(d.get("pot", 60.0))
	f.peak_age = int(d.get("peak", 29))
	f.team_id = int(d.get("team", -1))
	f.contract = d.get("contract", {})
	f.record = d.get("rec", f.record)
	f.amateur = d.get("am", f.amateur)
	f.history = (d.get("hist", []) as Array).map(_unpack_hist)
	f._packed_history()
	f.rating = float(d.get("rating", 1200.0))
	f.streak = int(d.get("streak", 0))
	f.last_fight_week = int(d.get("last_fw", -999))
	f.gift = String(d.get("gift", ""))
	f.path = String(d.get("tj", ""))
	f.pre_week = int(d.get("pw", -999))
	f.pre_streak = int(d.get("ps", 0))
	f.condition = float(d.get("cond", 100.0))
	f.injury = d.get("inj", {})
	f.suspension = int(d.get("susp", 0))
	f.popularity = float(d.get("pop", 10.0))
	f.wear = float(d.get("wear", 0.0))
	f.retired = bool(d.get("ret", false))
	f.retired_week = int(d.get("rw", -1))
	f.titles_won = int(d.get("titles", 0))
	f.title_defenses = int(d.get("defs", 0))
	f.training = d.get("train", {"focus": "equilibrado", "intensity": 1})
	f.bout_id = int(d.get("bout", -1))
	f.challenge_lock = int(d.get("ch_lock", -999))
	f.progress = _attr_map(d.get("prog", {}), false)
	f.traits = d.get("traits", [])
	var st: Variant = d.get("st", {})
	if st is Array:
		if (st as Array).size() >= STAT_KEYS.size():
			for i in STAT_KEYS.size():
				f.stats[STAT_KEYS[i]] = float(st[i]) if STAT_KEYS[i] in ["t", "ctrl"] else int(st[i])
		if (st as Array).size() >= STAT_KEYS.size() + TARGET_KEYS.size():
			for i in TARGET_KEYS.size():
				f.stats[TARGET_KEYS[i]] = int(st[STAT_KEYS.size() + i])
	else:
		f.stats = st
	f.curve = (d.get("cv", []) as Array).map(func(v): return int(v))
	f.curve_w0 = int(d.get("cv0", 0))
	f.marks = []
	for k: String in String(d.get("mk0", "")).split(",", false):
		f.marks.append([k, -9999])
	for mk: Array in d.get("marks", []):
		f.marks.append([String(mk[0]), int(mk[1])])
	f.snaps = d.get("snaps", [])
	f.morale = float(d.get("mor", 60.0))
	f.mood_log = d.get("mlog", [])
	f.talk_week = int(d.get("talk", -999))
	f.promise = d.get("prom", {})
	f.plan = d.get("plan", {})
	f.push_until = int(d.get("push", -999))
	f.known = float(d.get("known", 0.0))
	f.camp = d.get("camp", {})
	f.from_gym = int(d.get("fg", -1))
	f.rest_until = int(d.get("rst", -999))
	f.free_note = int(d.get("fn", -999))
	f.inj_log = d.get("ilog", [])
	f.sequelae = d.get("seqs", [])
	f.relapse = d.get("rel", {})
	f.ko_log = (d.get("kol", []) as Array).map(func(v): return int(v))
	f.conc_until = int(d.get("conc", -999))
	f.alog = d.get("alog", [])
	f.diet = String(d.get("diet", "controlado"))
	f.dope = d.get("dope", {})
	f.promo = d.get("promo", {})
	f.image = float(d.get("img", 0.0))
	f.respect = float(d.get("resp", -1.0))
	f.sig = String(d.get("sig", ""))
	f.rivals_past = d.get("rpast", [])
	f.past_teams = d.get("pteams", [])
	f.team_since = int(d.get("tsince", -999))
	f.vida = d.get("vida", {})
	f.league = d.get("lg", {})
	f.earn = d.get("earn", {})
	f.social = d.get("soc", {})
	f.look["body_h"] = f.height_cm
	f.look["body_kg"] = snappedf(f.natural_kg, 0.01)
	# Lutadora nunca tem barba (saves antigos podiam trazer "bd" no visual dela) e o rosto
	# feminino depende da marca "fem" no visual.
	if f.sex == "f":
		f.look["fem"] = 1
		f.look.erase("bd")
		f.look0.erase("bd")
	return f
