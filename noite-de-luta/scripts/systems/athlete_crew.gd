extends RefCounted
## A produção do evento: quem chama para o ensaio do cartaz, manda a equipe de filmagem para a academia e avisa, na semana
## da luta, o que vem agora. É um contato do celular; o que ela diz sai do que já foi feito nesta luta.
##
## A filmagem pendente fica em `w.athlete.pr.film`: {"b": luta, "k": assunto, "s": nota do treino filmado ou -1}
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const People := preload("res://scripts/systems/athlete_people.gd")

## Assunto da filmagem: [o que ele responde, o que a produção diz, e depois: boa, mais ou menos, ruim].
const FILM := {
	"trabalho": ["Filmem o meu próximo treino. Sem cortar nada.", "Fechado. Quando você entrar na academia, a câmera já vai estar ligada.",
		"A edição não conseguiu cortar um segundo. Vai ao ar inteiro.", "Ficou bom. A parte do suor ficou ótima.", "Deu para salvar na edição. Salvar é uma palavra forte."],
	"cena": ["Tenho uma ideia. Levem a melhor câmera para a academia.", "Estou com medo e com a bateria cheia.",
		"Estão compartilhando mais rápido do que a gente consegue contar.", "Ficou engraçado. Era para ser engraçado?", "O chefe perguntou o que era aquilo. Eu também."],
	"casa": ["Venham na minha casa. Conheçam quem manda.", "A equipe inteira foi alimentada à força. Que lugar bom.", "", "", ""],
	"fechar": ["Esta semana não. A porta fica fechada.", "Entendido. Uma porta fechada também dá imagem.", "", "", ""],
}
const ASK_POSTER := ["Oi! É da produção do evento. O cartaz somos eu, uma câmera emprestada e um lençol preto. Passa aqui?",
	"Oi! É da produção. Falta a sua cara no cartaz. O estúdio está livre.", "Aqui é da produção. Estúdio, luz e fotógrafa prontos para o cartaz da luta.",
	"Aqui é da produção. É a maior noite do ano e o cartaz tem dois rostos. Falta o seu."]
const ASK_FILM := ["Consegui uma tarde de câmera com você. O que a gente mostra?", "Temos uma equipe livre para a chamada da luta. O que a gente filma?",
	"A chamada da luta vai ao ar antes do evento. O que você quer que vejam?", "São quatro câmeras e a sua história, em horário nobre. Por onde a gente começa?"]
## O recado de cada compromisso da semana da luta.
const CALL := {"treino_aberto": "Quarta é o treino aberto. O tatame é seu e a arquibancada é deles.", "coletiva": "Quinta tem coletiva. Mesa, água e muita pergunta.",
	"corte": "O hotel liberou a banheira e a sauna. O médico fica na porta.", "pesagem": "Está na hora da balança. O palco já tem gente gritando.",
	"encarada": "Falta a encarada. Câmera no rosto e ninguém pisca."}
const DONE := {"anuncio": "O cartaz foi para a rua. Já arrancaram três para levar para casa.", "treino_aberto": "O treino aberto lotou. Teve gente em cima do extintor.",
	"coletiva": "A coletiva rendeu manchete.", "corte": "O médico liberou. Aguenta mais um pouco.", "pesagem": "Peso registrado. Pode beber água.", "encarada": "Está tudo gravado. Agora é com vocês dois."}


static func film_state(w: GameWorld, b: Bout) -> Dictionary:
	var d: Dictionary = Promo.state(w).get("film", {})
	return d if b != null and int(d.get("b", -1)) == b.id else {}


## O treino que vem vai ser filmado?
static func filming(w: GameWorld, f: Fighter) -> String:
	var d := film_state(w, Camp.bout_of(w, f))
	return String(d.k) if not d.is_empty() and float(d.s) < 0.0 and String(d.k) in ["trabalho", "cena"] else ""


## O que a produção espera dele agora: um passo da promoção ou "".
static func waits(w: GameWorld, f: Fighter) -> String:
	var b := Camp.bout_of(w, f)
	if b == null:
		return ""
	if b.week == w.week:
		return Promo.next(w, f)
	if Promo.open(w, f, b, "anuncio"):
		return "anuncio"
	return "bastidores" if Promo.open(w, f, b, "bastidores") and film_state(w, b).is_empty() else ""


## A conversa inteira desta luta: [[é dele?, texto, é o cartaz?]].
static func chat(w: GameWorld, f: Fighter) -> Array:
	var b := Camp.bout_of(w, f)
	if b == null:
		return []
	var out: Array = []
	var log := Promo.did(w, b)
	var n := Promo.size_of(w, b)
	if log.has("anuncio") or Promo.open(w, f, b, "anuncio"):
		out.append([false, ASK_POSTER[n], false])
		if log.has("anuncio"):
			out.append([true, "Estou indo." if float(log.anuncio.s) >= 0.0 else "Usa uma foto antiga.", false])
			if not Promo.poster_of(w, b).is_empty():
				out.append([false, "", true])
			out.append([false, DONE.anuncio, false])
	var film := film_state(w, b)
	if not film.is_empty() or Promo.open(w, f, b, "bastidores") and not Promo.open(w, f, b, "anuncio"):
		out.append([false, ASK_FILM[n], false])
		if not film.is_empty():
			var row: Array = FILM[film.k]
			out.append([true, row[0], false])
			out.append([false, row[1], false])
			if float(film.s) >= 0.0 and String(row[2]) != "":
				out.append([false, row[2 if float(film.s) >= 0.68 else (3 if float(film.s) >= 0.36 else 4)], false])
	if b.week == w.week:
		var now := Promo.next(w, f)
		for k: String in Promo.road(w, f, b):
			if log.has(k):
				out.append([false, DONE[k], false])
			elif k == now:
				out.append([false, CALL[k], false])
	return out


static func last(w: GameWorld, f: Fighter) -> String:
	var rows := chat(w, f).filter(func(r: Array) -> bool: return String(r[1]) != "")
	return I18n.t(String(rows.back()[1])) if not rows.is_empty() else ""


## Ele escolhe o que a equipe filma. Casa e porta fechada se resolvem na hora; treino e cena esperam a academia.
static func film(w: GameWorld, f: Fighter, k: String) -> void:
	var b := Camp.bout_of(w, f)
	if not FILM.has(k) or b == null or not Promo.open(w, f, b, "bastidores") or not film_state(w, b).is_empty():
		return
	var s := -1.0
	if k == "casa":
		s = clampf(0.45 + People.kin_bond(w) / 200.0, 0.0, 1.0) if not People.real(w, f) else 0.6
		Promo.finish(w, f, "bastidores", k, s)
		if not People.real(w, f):
			for p: Dictionary in People.kin(w):
				People.feel(w, p, 3.0, "A filmagem em casa")
	elif k == "fechar":
		s = 0.6
		Promo.finish(w, f, "bastidores", k, s)
	Promo.state(w)["film"] = {"b": b.id, "k": k, "s": s}


## O treino filmado acabou. Devolve o que a produção achou, ou "" quando não havia câmera.
static func filmed(w: GameWorld, f: Fighter, score: float) -> String:
	var k := filming(w, f)
	if k == "":
		return ""
	var b := Camp.bout_of(w, f)
	var v := clampf(score, 0.0, 1.0)
	Promo.finish(w, f, "bastidores", k, v)
	film_state(w, b)["s"] = snappedf(v, 0.01)
	return I18n.t(String(FILM[k][2 if v >= 0.68 else (3 if v >= 0.36 else 4)]))


## Fim da semana: quem marcou e não apareceu na academia fica com o que a equipe conseguiu gravar.
static func week(w: GameWorld, f: Fighter) -> void:
	var b := Camp.bout_of(w, f)
	if b != null and filming(w, f) != "" and b.week - w.week <= 1:
		filmed(w, f, Promo.ALONE)
