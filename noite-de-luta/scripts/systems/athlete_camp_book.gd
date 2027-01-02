extends RefCounted
## Os imprevistos do camp, no mesmo formato das histórias da vida (athlete_story_book.gd). A proporção segue o que derruba
## e atrapalha luta de verdade: lesão de treino na frente, depois adversário que troca, doença, peso e data.
## Marca própria: #spa é o parceiro de sparring de agora.
const STORIES := {
	"supercilio": {"who": "fisio", "when": ["luta", "spar_semana", "inteiro"], "cool": 34, "w": 1.5, "real": true, "s": {
		"a": {"t": ["Abriu o supercílio no sparring. Seis pontos.", "Bonito não ficou. Firme, ficou."], "o": [
			["Duas semanas sem contato.", {"sem_spar": 2, "v": 2}, "Assim fecha direito. Vai de vídeo, corrida e paciência."],
			["Cola isso. Amanhã eu treino.", {"v": -3, "sorte": [0.42, "abre", "ok", 2]}, "Você é quem sabe. O corte também sabe."]]},
		"abre": {"t": ["Abriu de novo. Mesmo lugar, dois pontos a mais.", "Agora é ordem minha: ninguém encosta no seu rosto."], "fx": {"sem_spar": 2, "rt": {"sharp": -6.0}, "moral": -3}},
		"ok": {"t": ["Fechou. Mérito da cola, não seu."], "fx": {"v": 1}}}},
	"gripe": {"who": "fisio", "when": ["luta", "sem_semana"], "cool": 44, "w": 1.1, "real": true, "s": {
		"a": {"t": ["Trinta e nove de febre. Senta aqui na maca.", "Metade da academia está espirrando."], "o": [
			["Três dias de cama.", {"rt": {"sore": 4}, "v": 2}, "Cama, soro e celular longe."],
			["Febre sai no suor.", {"v": -2, "sorte": [0.5, "ok", "pior", 1]}, "Isso é história de avô."]]},
		"ok": {"t": ["Você suou a gripe. Não conta para ninguém que deu certo."], "fx": {"moral": 2}},
		"pior": {"t": ["Desceu para o peito. Antibiótico por uma semana.", "Bem que eu falei. Não vou falar de novo. Mas falei."], "fx": {"rt": {"sore": 7, "gas": -8.0}, "cond": -14, "moral": -3}}}},
	"parceiro_fora": {"who": "tecnico", "when": ["luta", "spar_semana", "tem_spar"], "cool": 30, "w": 1.3, "real": true, "s": {
		"a": {"t": ["#spa torceu o tornozelo no aquecimento. Um mês fora.", "Era quem mais ajudava para #opp."], "o": [
			["Traz alguém de fora. Eu pago.", {"cash": -700, "spar_novo": "fora", "rt": {"read": 4.0}}, "Vou ligar para quem me deve favor."],
			["Eu me viro com a turma.", {"v": 1, "spar_novo": "casa"}, "Então faz eles baterem de verdade."],
			["Fico no saco até ele voltar.", {"spar_novo": "casa", "rt": {"sharp": -8.0}}, "Saco não finta. Você vai sentir falta."]]}}},
	"espiao": {"who": "tecnico", "when": ["luta", "tem_spar"], "min": 12, "cool": 0, "w": 1.0, "s": {
		"a": {"t": ["Descobri por que #opp sabe tudo do nosso camp.", "O rapaz que entrou mês passado filma o treino e manda para o outro lado."], "o": [
			["Põe para fora hoje.", {"resp": 1, "v": 2}, "Já está com a mochila na mão."],
			["Deixa. Treina uma mentira na frente dele.", {"v": 5, "sorte": [0.7, "caiu", "nao", 2]}, "Você é pior do que eu pensava. Gostei."],
			["Vou falar com ele.", {"resp": 2, "moral": 2, "em": ["chora", 1]}, "Fala. Eu fico na porta."]]},
		"caiu": {"t": ["#opp montou o plano inteiro em cima da sua perna de trás machucada.", "A perna de trás que não está machucada."], "fx": {"rt": {"read": 14.0}, "moral": 5}},
		"nao": {"t": ["Ele percebeu a encenação. Sumiu antes do café.", "Pelo menos foi engraçado."], "fx": {"rt": {"read": 3.0}}},
		"chora": {"t": ["Ele devia aluguel para alguém de lá. Pediu desculpa chorando.", "Voltou a treinar hoje. Ninguém fala com ele. Você falou."], "fx": {"resp": 2, "v": 2}}}},
	"balanca": {"who": "tecnico", "when": ["luta", "rt_peso"], "cool": 9, "w": 2.6, "real": true, "s": {
		"a": {"t": ["A balança não mexe faz dez dias.", "Ela não tem pena. Eu também não."], "o": [
			["Corta o meu jantar.", {"rt": {"kg": -0.9, "gas": -3.0}, "cond": -4, "moral": -2}, "Toma água e dorme antes da fome."],
			["Mais uma corrida, de madrugada.", {"rt": {"kg": -0.7, "atl": 0.6}, "v": 2}, "Cinco e meia. Eu vou de bicicleta."],
			["Deixa para a última semana.", {"v": -3}, "Essa conta chega na quinta-feira. Ela sempre chega."]]}}},
	"estafilo": {"who": "fisio", "when": ["luta", "sem_semana"], "min": 10, "cool": 0, "w": 0.7, "s": {
		"a": {"t": ["Essa bolha no joelho não é bolha. É estafilococo.", "Se a comissão vir isso, não tem luta."], "o": [
			["Antibiótico e casa. Já.", {"rt": {"sore": 6, "gas": -5.0}, "v": 3}, "Uma semana fora do tatame. E ninguém usa a sua toalha."],
			["Cobre e ninguém fica sabendo.", {"resp": -2, "v": -5, "sorte": [0.5, "some", "espalha", 2]}, "Eu não ouvi isso."]]},
		"some": {"t": ["Secou sozinha. Você teve sorte e eu perdi o sono."], "fx": {"moral": 1}},
		"espalha": {"t": ["Três colegas pegaram. O técnico já sabe de onde veio.", "Lavei o tatame com cloro duas vezes."], "fx": {"tec": -10, "resp": -3, "cond": -10, "rt": {"sore": 5}}}}},
	"sem_sono": {"who": "tecnico", "when": ["rt_pesado"], "cool": 12, "w": 2.8, "real": true, "s": {
		"a": {"t": ["Você errou a mesma entrada três vezes hoje.", "Está dormindo quantas horas?"], "o": [
			["Quatro. A cabeça não desliga.", {"rt": {"sore": 3, "atl": -0.9}, "v": 3}, "Amanhã você só aparece depois do almoço. É ordem."],
			["O suficiente.", {"rt": {"atl": 0.4}, "v": -2}, "Então para de mentir e dorme."],
			["Mais um round que passa.", {"rt": {"sharp": 3.0, "atl": 0.9}}, "É assim que a gente perde gente boa."]]}}},
	"guerra": {"who": "tecnico", "when": ["rt_guerra", "tem_spar"], "cool": 26, "w": 2.6, "s": {
		"a": {"t": ["Você apagou #spa hoje.", "Ele levantou e ficou perguntando que dia era. A sala inteira ficou quieta."], "o": [
			["Vou na casa dele agora.", {"resp": 2, "v": 4, "moral": 1, "rt": {"hit": 0}}, "Leva fruta. E baixa essa mão no sparring."],
			["Aqui não é balé.", {"resp": -2, "v": -6, "em": ["vazio", 2]}, "Não. É a sua equipe."],
			["Pede desculpa por mim.", {"v": -3}, "Eu não sou carteiro."]]},
		"vazio": {"t": ["Ninguém quis subir para fazer sparring com você hoje.", "Engraçado como o tatame fica grande."], "fx": {"rt": {"sharp": -7.0}, "moral": -3}}}},
	"apagou": {"who": "tecnico", "when": ["rt_guerra", "luta"], "cool": 40, "w": 2.0, "real": true, "s": {
		"a": {"t": ["Você se lembra do segundo round de hoje?", "Porque eu lembro. Você caiu."], "o": [
			["Não lembro.", {"sem_spar": 3, "v": 5, "rt": {"hit": 0}}, "Obrigado por falar a verdade. Três semanas sem pancada."],
			["Lembro. Estou bem.", {"v": -3, "sorte": [0.55, "nada", "tonto", 1]}, "Não lembra. Vi na sua cara."]]},
		"nada": {"t": ["Os exames vieram limpos. Você teve sorte.", "Sorte não é preparação."], "fx": {"rt": {"hit": 1}}},
		"tonto": {"t": ["Você pôs a mão na parede para amarrar o tênis.", "Acabou o sparring deste camp. Não estou perguntando."], "fx": {"sem_spar": 6, "cond": -8, "moral": -4}}}},
	"cinta": {"who": "fisio", "when": ["luta", "spar_semana"], "cool": 40, "w": 1.0, "real": true, "s": {
		"a": {"t": ["A costela não quebrou. Trincou.", "Dói para rir, para dormir e para girar o quadril."], "o": [
			["Enfaixa. Sem queda e sem chão.", {"sem_spar": 2, "rt": {"sore": 2, "gas": -3.0}, "v": 2}, "Respira curto e fica longe de piada."],
			["Injeta e segue o plano.", {"cash": -350, "sorte": [0.35, "quebra", "passa", 2]}, "Funciona por seis horas. Depois ela lembra."]]},
		"passa": {"t": ["Calcificou. Você é feito de quê?"], "fx": {"moral": 3}},
		"quebra": {"t": ["Agora quebrou.", "Eu já marquei a radiografia. Vai sentado."], "fx": {"machuca_ja": "costela", "moral": -4}}}},
	"troca": {"who": "empresario", "fora": "novo:promotor", "when": ["trocou"], "cool": 1, "w": 9.0, "real": true, "forte": true, "s": {
		"a": {"t": ["Mudou tudo. O outro saiu da luta e quem entra é #opp.", "Mesma noite, mesmo card. Vídeo novo, plano novo."], "o": [
			["Eu luto com qualquer um.", {"resp": 2, "moral": 2, "trocou": "sim"}, "É por isso que eles te ligam primeiro."],
			["Então a bolsa também muda.", {"trocou": "pede"}, "Deixa eu ver o que dá para arrancar."],
			["Esse, não. Tira o meu nome.", {"resp": -3, "trocou": "nao"}, "Certo. Não vai pegar bem, mas a cabeça é sua."]]},
		"mais": {"t": ["Arranquei um quinto a mais. Eles reclamaram, mas pagaram."], "fx": {"v": 2, "moral": 2}},
		"igual": {"t": ["Não subiram um centavo. A luta é a mesma."], "fx": {}}}},
	"caiu": {"who": "empresario", "fora": "novo:promotor", "when": ["caiu"], "cool": 1, "w": 9.0, "real": true, "forte": true, "s": {
		"a": {"t": ["A sua luta caiu. Não tem substituto.", "Semanas de camp e nenhuma noite. Eu sei."], "o": [
			["Me acha outra. Estou no peso.", {"curta_ou": "nada"}, "Me dá uma hora e três telefones."],
			["Vou descansar.", {"cond": 6, "moral": 1}, "Vai. Come um prato de verdade."],
			["Quem paga o meu camp?", {"cash": 450, "v": -1}, "Consegui uma ajuda de custo. Foi no grito."]]},
		"b": {"t": ["Achei. Assina antes que eles pensem."], "fx": {"v": 4, "resp": 1}},
		"nada": {"t": ["Liguei para todo mundo. Ninguém com vaga.", "Guarda a forma. Ela vai valer."], "fx": {"moral": -1}}}},
}
