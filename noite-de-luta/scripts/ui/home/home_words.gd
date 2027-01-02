extends RefCounted
## O que o técnico diz quando o atleta chega na tela inicial: uma frase curta, da situação dele, que muda com a semana.
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Rt := preload("res://scripts/systems/athlete_camp.gd")
const Day := preload("res://scripts/systems/gym_day.gd")

const LINES := {
	"lesao": ["Primeiro o corpo. O resto espera.", "Quem volta antes da hora volta duas vezes.", "Vem mesmo sem treinar. Ver também ensina."],
	"gancho": ["Sem luta por enquanto. Ninguém proibiu de ficar melhor.", "Esse tempo parado passa. Usa ele."],
	"venceu": ["Hoje comemora. Terça a gente conversa sobre o que deu errado na vitória.", "Ganhou bonito. Agora dorme, que amanhã já tem gente estudando você.", "Era isso que eu via no treino. Agora todo mundo viu."],
	"perdeu": ["Perder ensina. Mas só quem volta para a aula.", "Chega em casa, come e dorme. O vídeo a gente vê quando parar de doer.", "Eu errei junto com você. Terça a gente conserta."],
	"cansado": ["Você está no osso. Esta semana é cama, comida e piscina.", "Olheira desse tamanho não treina. Vai dormir.", "Corpo cansado aprende errado. Tira o pé."],
	"proposta": ["Chegou luta no seu celular. Olha o nome antes de olhar o dinheiro.", "Tem gente querendo te enfrentar. Lê tudo antes de dizer sim.", "Proposta na mesa. Me fala o nome e eu te digo se é hora."],
	"amador": ["Tem campeonato na parede esperando o seu nome.", "Campeonato é onde a gente descobre o que o treino esconde.", "Escolhe um cartaz ali no mural e assina. O resto a gente treina."],
	"inscrito": ["Campeonato é mais de uma luta. Guarda fôlego até no aquecimento.", "Ninguém ganha campeonato na primeira luta. Mas dá para perder nela.", "Chega com o peso batido e a cabeça leve. O resto está treinado."],
	"casada": ["Luta casada é prova curta. Entra já acordado.", "Uma luta só. Não guarda nada para depois."],
	"estreia": ["Estreia boa é contra alguém que bate de volta. Escolhe direito.", "Profissional não tem caneleira nem segunda chance no mesmo dia.", "Sua primeira luta profissional vai estar na internet para sempre. Capricha."],
	"fora": ["Ninguém te liga se ninguém te viu. Luta, ganha, aparece.", "Duas vitórias seguidas e o telefone toca sozinho.", "Ranking é fila. E fila anda para quem aparece."],
	"lista": ["Você está na lista. Agora eles estudam você.", "Daqui para cima ninguém mais erra de graça.", "Quem está atrás de você também treina hoje."],
	"topo": ["Falta pouco nome entre você e o cinturão. Não pula nenhum.", "O campeão já sabe quem você é. Dá trabalho para ele dormir."],
	"campeao": ["Todo mundo na categoria acorda pensando em você. Acorda antes.", "Cinturão pesa mais na segunda vez que você veste.", "Agora o alvo é seu. Treina como se ainda fosse atrás dele."],
	"liga": ["A liga marca a próxima. O nosso trabalho é estar pronto quando ela ligar.", "Contrato bom é o que te pega treinado."],
}


static func coach(w: GameWorld, f: Fighter) -> String:
	if f.retired:
		return ""
	var hurt := not f.injury.is_empty()
	if Rt.bout(w, f) != null and not hurt and not (Am.on(w) and Day.fresh_from_cup(w)):
		if Am.on(w) and absi(hash([w.seed, w.week])) % 2 == 0:
			return _say(w, f, "casada" if String(Am.entry(w).get("k", "")) == "inter" else "inscrito")
		return Rt.eye(w, f)
	return _say(w, f, _case(w, f, hurt))


static func _case(w: GameWorld, f: Fighter, hurt: bool) -> String:
	if Am.on(w) and Day.fresh_from_cup(w):
		var last: Array = f.vida.get("medalhas", [])
		return "venceu" if not last.is_empty() and int(last.back()[0]) == w.week and int(last.back()[2]) == 1 else "perdeu"
	if f.last_fight_week == w.week and not f.history.is_empty():
		return "venceu" if String(f.history.back().res) == "V" else "perdeu"
	if hurt:
		return "lesao"
	if f.suspension > 0:
		return "gancho"
	if f.condition < 55.0:
		return "cansado"
	if not Mode.offers(w, f).is_empty():
		return "proposta"
	if Am.on(w):
		return "amador"
	if not f.is_pro():
		return "estreia"
	var rank := w.rank_of(f)
	if rank == 0:
		return "campeao"
	if Leagues.signed(f):
		return "liga"
	return "topo" if rank > 0 and rank <= 4 else ("lista" if rank > 0 else "fora")


static func _say(w: GameWorld, f: Fighter, k: String) -> String:
	var rows: Array = LINES[k]
	return Pedidos.gender(f, I18n.t(String(rows[absi(hash([w.seed, w.week, k])) % rows.size()])))
