extends RefCounted
## A promoção da luta vivida pelo atleta da pessoa: o que está na agenda, o que ele já fez, quanto valeu o capricho de cada
## cena e o que fica para sempre (recordes, caderno de respostas e cartazes). O efeito no mundo é todo de `SemanaLuta`; aqui
## só entra o que precisa de alguém jogando: o corte de peso, a divulgação que vira dinheiro e a memória de quem viveu.
##
## Guarda em `w.athlete.pr`: {"b": luta, "did": {passo: {"k", "s"}}, "rec": {passo: marca}, "book": [respostas], "posters": [cartazes]}
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const People := preload("res://scripts/systems/athlete_people.gd")

## O caminho da semana da luta, na ordem em que acontece, e o dia de cada coisa (0 = segunda).
const ROAD := ["treino_aberto", "coletiva", "corte", "pesagem", "encarada"]
const DAY := {"treino_aberto": 2, "coletiva": 3, "corte": 4, "pesagem": 4, "encarada": 4}
const DAYS := ["Segunda", "Terça", "Quarta", "Quinta", "Sexta", "Sábado", "Domingo"]
const NAMES := {"anuncio": "Ensaio do cartaz", "redes": "Redes", "bastidores": "Bastidores", "treino_aberto": "Treino aberto",
	"coletiva": "Coletiva", "corte": "Corte de peso", "pesagem": "Pesagem", "encarada": "Encarada"}
## Quem deixa a equipe resolver aparece, mas sem brilho.
const ALONE := 0.34
const POSTERS := 24
const FOLDER := "user://cartazes"


static func state(w: GameWorld) -> Dictionary:
	var s: Dictionary = w.athlete.get("pr", {})
	if s.is_empty():
		s = {"b": -1, "did": {}, "rec": {}, "book": [], "posters": []}
		w.athlete["pr"] = s
	return s


## O que ele já fez nesta luta.
static func did(w: GameWorld, b: Bout) -> Dictionary:
	var s := state(w)
	if b != null and int(s.b) != b.id:
		s["b"] = b.id
		s["did"] = {}
	return s.did


## O dia da semana de cada passo. Noite de terça (Contender Series) tem tudo na segunda.
static func day_of(w: GameWorld, b: Bout, k: String) -> int:
	return 0 if closed(w, b) else int(DAY.get(k, 4))


## Noite sem público e sem coletiva: só a balança, a encarada e as câmeras da casa.
static func closed(w: GameWorld, b: Bout) -> bool:
	var ev := w.event(b.event_id) if b != null else null
	return ev != null and ev.kind == "dwcs"


static func name_of(k: String) -> String:
	return I18n.t(String(NAMES.get(k, k)))


## Tamanho do palco, de 0 a 3: a mesma semana cresce com a carreira. 0 é o ginásio do bairro, 3 é a luta principal da
## maior liga.
static func size_of(w: GameWorld, b: Bout) -> int:
	var ev := w.event(b.event_id)
	if ev == null:
		return 0
	var n := 2 if ev.tier >= 2 else (1 if ev.tier == 1 or b.lg != "" else 0)
	return mini(3, n + (1 if b.title or b.interim or b.main_event else 0))


## Este compromisso existe nesta luta? Evento pequeno não fecha praça para treino aberto, e quem chega no peso não precisa
## de banheira.
static func exists(w: GameWorld, f: Fighter, b: Bout, k: String) -> bool:
	if closed(w, b) and k in ["treino_aberto", "coletiva"]:
		return false
	match k:
		"treino_aberto":
			return size_of(w, b) >= 2 or size_of(w, b) == 1 and (b.main_event or b.title or f.popularity >= 40.0)
		"corte":
			return over(w, f, b) >= 0.15
	return true


static func road(w: GameWorld, f: Fighter, b: Bout) -> Array:
	return ROAD.filter(func(k: String) -> bool: return did(w, b).has(k) or exists(w, f, b, k))


## Dá para fazer agora?
static func open(w: GameWorld, f: Fighter, b: Bout, k: String) -> bool:
	if b == null or b.status != "marcada" or did(w, b).has(k) and k != "redes":
		return false
	if k == "corte":
		return b.week == w.week and b.weigh.is_empty() and exists(w, f, b, k)
	return SemanaLuta.aberto(w, b, f, k) and exists(w, f, b, k)


## O próximo compromisso da semana da luta, ou "" quando só falta lutar.
static func next(w: GameWorld, f: Fighter) -> String:
	var b := Camp.bout_of(w, f)
	if b == null or b.week != w.week:
		return ""
	for k: String in road(w, f, b):
		if open(w, f, b, k):
			return k
	return ""


## A agenda que a tela mostra: [{"k", "name", "when", "done", "open"}]. Antes da semana da luta entram o cartaz, as redes e a
## equipe de filmagem; na semana, os cinco compromissos.
static func agenda(w: GameWorld, f: Fighter) -> Array:
	var b := Camp.bout_of(w, f)
	if b == null:
		return []
	var out: Array = []
	var log := did(w, b)
	for k: String in ["anuncio", "bastidores"]:
		if open(w, f, b, k) or log.has(k):
			var left := b.week - w.week
			out.append({"k": k, "name": name_of(k), "when": I18n.t("Até a semana da luta") if left > 1 else I18n.t("Última semana"), "done": log.has(k), "open": open(w, f, b, k)})
	if b.week == w.week:
		var first := next(w, f)
		for k: String in road(w, f, b):
			out.append({"k": k, "name": name_of(k), "when": I18n.t(DAYS[day_of(w, b, k)]), "done": not open(w, f, b, k), "open": k == first})
	return out


## Quantas coisas da divulgação esperam por ele sem ser obrigação da semana.
static func waiting(w: GameWorld, f: Fighter) -> Array:
	var b := Camp.bout_of(w, f)
	return ["anuncio", "bastidores"].filter(func(k: String) -> bool: return open(w, f, b, k)) if b != null else []


# --- O corte ----------------------------------------------------------------------------------

## Quilos acima do limite na véspera da pesagem.
static func over(w: GameWorld, f: Fighter, b: Bout) -> float:
	return maxf(0.0, float(Rt.state(w, f).kg) - WeightPlan.scale_limit(b, Promotions.rules_for_bout(w, b)))


## O que o corte jogado deixa para a balança e para a noite: o peso e o preço que o corpo paga.
static func set_cut(w: GameWorld, f: Fighter, b: Bout, kg: float, strain: float) -> void:
	f.camp["balanca"] = {"bout": b.id, "kg": snappedf(kg, 0.1), "harsh": snappedf(maxf(0.0, strain), 0.001)}


## O preço normal deste corte, sem ninguém errar a mão.
static func fair_strain(w: GameWorld, f: Fighter, b: Bout) -> float:
	var top := WeightPlan.scale_limit(b, Promotions.rules_for_bout(w, b))
	var rule := String(Promotions.rules_for_bout(w, b).get("weigh", "vespera"))
	var hard := 1.6 if rule == "mesmo_dia" else (1.35 if rule == "hidratacao" else 1.0)
	return Rt.harsh_of(over(w, f, b) / top * hard)


# --- Fazer e pular ----------------------------------------------------------------------------

## A equipe resolve no lugar dele.
static func skip(w: GameWorld, f: Fighter, k: String) -> void:
	var b := Camp.bout_of(w, f)
	if b == null or not open(w, f, b, k):
		return
	if k == "corte":
		did(w, b)[k] = {"k": "", "s": -1.0}
		return
	if k == "pesagem":
		Career.weigh_in(w, b)
	var opt := SemanaLuta.jeito(w, b, f, k)
	SemanaLuta.aplica(w, b, f, k, opt, ALONE)
	did(w, b)[k] = {"k": opt, "s": -1.0}


## Tudo o que faltava da semana, antes de o portão fechar.
static func skip_all(w: GameWorld, f: Fighter) -> void:
	for n in 8:
		var k := next(w, f)
		if k == "":
			return
		skip(w, f, k)


## Fecha uma cena jogada. `score` de 0 a 1 é o capricho; `mark` é a marca da cena (pontos, segundos), para o recorde.
## Devolve o que o cartão mostra: {"text", "rows": [[nome, valor, bom?]], "record": bool, "before": marca antiga, "fx": efeito}.
static func finish(w: GameWorld, f: Fighter, k: String, opt: String, score: float, mark := 0.0, contra := false) -> Dictionary:
	var b := Camp.bout_of(w, f)
	var out := {"text": "", "rows": [], "record": false, "before": 0.0, "fx": {}}
	if b == null or not open(w, f, b, k):
		return out
	var o := w.fighter(b.other(f.id))
	var fans := Social.followers(f)
	var heat := Rivalry.heat(w, f, o)
	var hype := SemanaLuta.estado(w, b)
	var fx := {}
	if k != "corte":
		fx = SemanaLuta.aplica(w, b, f, k, opt, score, contra)
		out["text"] = String(fx.get("texto", ""))
	did(w, b)[k] = {"k": opt, "s": snappedf(score, 0.01)}
	out["fx"] = fx
	var now := SemanaLuta.estado(w, b)
	var rows: Array = out.rows
	var up := float(now.hype) - float(hype.hype)
	if k == "coletiva":
		for r: Array in Press.hype_reasons(b):
			up += float(r[1])
	if up >= 0.05:
		rows.append([I18n.t("Hype da luta"), "+%s" % Fmt.dec(up, 1), true])
	var hotter := Rivalry.heat(w, f, o) - heat
	if absf(hotter) >= 1.0:
		rows.append([I18n.t("Rivalidade"), ("+%d" if hotter > 0.0 else "%d") % roundi(hotter), hotter > 0.0])
	if not fx.is_empty():
		var head: Array = fx.get("cabeca", [0.0, 0.0])
		if absf(float(head[0])) >= 0.03:
			rows.append([I18n.t("Sua cabeça"), I18n.t("no lugar") if float(head[0]) > 0.0 else I18n.t("agitada"), float(head[0]) > 0.0])
		if float(head[1]) <= -0.03:
			rows.append([I18n.t("Cabeça de %s") % o.short_name(), I18n.t("mexida"), true])
		if float(fx.get("multa", 0.0)) > 0.0:
			rows.append([I18n.t("Multa"), Fmt.money(float(fx.multa)), false])
	var more := Social.followers(f) - fans
	if more >= 10:
		rows.append([I18n.t("Seguidores"), "+" + Fmt.thousands(more), true])
	if mark > 0.0:
		var rec: Dictionary = state(w).rec
		out["before"] = float(rec.get(k, 0.0))
		if mark > float(rec.get(k, 0.0)):
			out["record"] = float(rec.get(k, 0.0)) > 0.0
			rec[k] = snappedf(mark, 0.1)
	_home_talk(w, f, k, opt, score, fx)
	return out


# --- O que fica -------------------------------------------------------------------------------

## Resposta boa entra no caderno. Devolve verdadeiro quando é nova.
static func learn(w: GameWorld, id: String) -> bool:
	var book: Array = state(w).book
	if id in book:
		return false
	book.append(id)
	return true


## Arquivo de foto desta carreira. O número do mundo no nome separa uma carreira da outra no mesmo espaço.
static func file(w: GameWorld, tag: String) -> String:
	return "%s%s.webp" % [_stem(w), tag]


static func _stem(w: GameWorld) -> String:
	return "%s/%d_%x_" % [FOLDER, _slot(), absi(w.seed) & 0xffffff]


## O espaço da carreira aberta. As regras carregam antes dos autoloads, então ele é lido na hora; e pelo script,
## não pelo nó: a virada da semana roda em outra thread, onde a árvore não responde.
static func _slot() -> int:
	var keeper := load("res://scripts/autoload/game_manager.gd") as GDScript
	return maxi(1, int(keeper.get(&"slot"))) if keeper != null else 1


## Apaga as fotos da carreira que ocupava este espaço antes. Roda uma vez por carreira.
static func tidy(w: GameWorld) -> void:
	var s := state(w)
	if bool(s.get("tidy", false)):
		return
	s["tidy"] = true
	var dir := DirAccess.open(FOLDER)
	if dir == null:
		return
	var mine := _stem(w).get_file()
	for name_: String in dir.get_files():
		if name_.begins_with("%d_" % _slot()) and not name_.begins_with(mine):
			dir.remove(name_)


static func keep_poster(w: GameWorld, row: Dictionary) -> void:
	var all: Array = state(w).posters
	all.append(row)
	while all.size() > POSTERS:
		var old: Dictionary = all.pop_front()
		var path := String(old.get("p", ""))
		if path != "" and FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func poster_of(w: GameWorld, b: Bout) -> Dictionary:
	for p: Dictionary in state(w).posters:
		if b != null and int(p.get("b", -1)) == b.id:
			return p
	return {}


## Divulgação que vira dinheiro na noite: a casa paga por quem ajudou a vender.
static func bonus(b: Bout, f: Fighter) -> float:
	var v := float(b.promo.get("v", 0.0))
	return snappedf(float(b.purse_of(f.id).get("show", 0.0)) * clampf(v * 0.012, 0.0, 0.18), 10.0) if v >= 1.0 else 0.0


# --- Quem viu em casa --------------------------------------------------------------------------

## A semana da luta também passa na televisão da sala. Quem gosta dele comenta a cena que viu.
const HOME := {
	"coletiva:provocar": {"mae": ["Assisti a entrevista com a vizinha. Precisava falar daquele jeito?", "Que boca é essa, {meu filho|minha filha}? Não foi isso que eu ensinei."],
		"pai": ["Falou, agora sustenta.", "Gravei a parte em que {ele|ela} ficou sem resposta."], "par": ["Você estava um terror na entrevista. Eu ri sozinh[o|a] aqui.", "Todo mundo me mandou o vídeo. Todo mundo."],
		"amigo": ["Já virou figurinha no grupo.", "Aquela resposta eu vou usar no trabalho."]},
	"coletiva:respeito": {"mae": ["Fiquei orgulhosa. Falou bonito e não xingou ninguém."], "pai": ["Falou pouco e falou certo."], "par": ["Calm{o|a} daquele jeito você me assusta mais."], "amigo": ["Muito educad{o|a}. Cadê a provocação?"]},
	"coletiva:prometer": {"mae": ["Você prometeu na frente de todo mundo. Agora eu não durmo até sábado."], "pai": ["Promessa de microfone se paga no cage."], "amigo": ["Apostei um churrasco na sua promessa. Não me deixa na mão."]},
	"encarada:testa": {"mae": ["Quase desliguei a televisão. Não encosta em ninguém antes da hora!"], "par": ["Precisava encostar a testa? Eu gelei aqui."], "amigo": ["TESTA COM TESTA. Meu coração parou."]},
	"encarada:cumprimentar": {"mae": ["Gostei que você apertou a mão."], "pai": ["Apertou a mão. Certo. Sábado é outra conversa."]},
	"encarada:frio": {"par": ["Conheço esse olhar. É o mesmo de quando eu pego a última fatia."], "amigo": ["Você não piscou. Eu contei."]},
	"corte:": {"mae": ["Come alguma coisa assim que descer da balança. Promete.", "Você está com o rosto fino na foto. Tem gente cuidando de você aí?"], "par": ["Falta pouco. Já separei o que você vai comer primeiro."]},
	"pesagem:": {"mae": ["Peso batido! Agora come."], "pai": ["Bateu. Agora descansa essas pernas."], "amigo": ["Estava na tela do bar. Gritaram seu nome."]},
}


static func _home_talk(w: GameWorld, f: Fighter, k: String, opt: String, score: float, _fx: Dictionary) -> void:
	var rows: Dictionary = HOME.get(k + ":" + opt, HOME.get(k + ":", {}))
	if rows.is_empty() or People.real(w, f) or score < 0.3:
		return
	var Story: GDScript = load("res://scripts/systems/athlete_story.gd")
	var pool := People.all(w).filter(func(p: Dictionary) -> bool: return rows.has(String(p.k)) and not bool(p.get("gone", false)))
	if pool.is_empty():
		return
	var p: Dictionary = pool[absi(hash([w.seed, w.week, k, "sala"])) % pool.size()]
	Story.say(w, f, p, Story.one(w, "sala_" + k + opt + String(p.k), rows[String(p.k)]))
