extends RefCounted
## Nomes e falas do circuito amador. Só texto: quem faz andar é amateur_circuit.gd.
## {o|a} concorda com o atleta, [o|a] com a pessoa citada. Marcas: #eu #opp #tec #cid #camp.
const CUPS := ["Copa %s", "Taça %s", "Troféu %s", "Open %s"]
const CONT := {"UEFA": "Europeu Amador", "CONMEBOL": "Sul-Americano Amador", "CONCACAF": "Pan-Americano Amador", "CAF": "Africano Amador", "AFC": "Asiático Amador"}
const WORLD := [["Abu Dhabi", "UAE"], ["Almaty", "KAZ"], ["Belgrado", "SRB"], ["Praga", "CZE"], ["Tbilisi", "GEO"], ["Bangcoc", "THA"], ["São Paulo", "BRA"], ["Tashkent", "UZB"], ["Cidade do México", "MEX"]]
const KIND_NAMES := {"inter": "Interclubes", "copa": "Copa", "est": "Regional", "nac": "Nacional", "cont": "Continental", "mun": "Mundial"}
const ROUND_NAMES := {2: "Final", 4: "Semifinal", 8: "Quartas de final", 16: "Oitavas de final"}
const MEDALS := ["Ouro", "Prata", "Bronze"]

## O que dá para fazer entre uma luta e outra: [nome curto, nome no ginásio, fala de depois].
const ACTS := {
	"gelo": ["Gelo", "Gelo na canela", ["A canela adormece antes de doer de verdade.", "Dez minutos no gelo. O inchaço para de subir.", "Você conta até cem com o pé no balde. Duas vezes."]],
	"deita": ["Deitar", "Deitar no tatame", ["Meia-luz, toalha no rosto. O coração desce.", "Você apaga por sete minutos e acorda sem saber a cidade.", "Pernas na parede. O fôlego volta pelos pés."]],
	"come": ["Comer", "Arroz, banana e soro", ["Arroz frio, banana e soro. O corpo agradece em silêncio.", "Você come devagar, contando o tempo.", "Duas bananas e um pote de arroz da sua academia."]],
	"video": ["Estudar", "Ver a luta do próximo", ["#tec filmou tudo. Ele sempre baixa a mão esquerda quando sai.", "Você vê a mesma entrada três vezes. Agora ela tem aviso.", "Ele cansa no segundo. Está no vídeo."]],
	"fisio": ["Fisio", "Maca da fisioterapia", ["Fita nova, pomada no corte e um tapa no ombro: pode ir.", "Ela aperta onde dói e você finge que não.", "O supercílio para de abrir. Por enquanto."]],
	"familia": ["Arquibancada", "Subir na arquibancada", ["Trouxeram sanduíche. Você não pode comer, mas segura um pouco.", "Ninguém fala de luta. É isso que ajuda.", "Uma buzina de aniversário foi comprada só para hoje."]],
	"aquece": ["Aquecer", "Aquecer com o técnico", ["O suor desce na hora certa.", "Manopla, entrada, sprawl. As mãos acordaram.", "#tec segura a manopla e não fala nada. Quando ele não fala, está bom."]],
}

## Meta que o técnico pede para a luta: n, quem cumpre pela estatística, o que ensina e a frase.
const GOALS := {
	"td": {"n": 2, "a": "queda", "t": "Duas quedas. Bota ele no chão e fica em cima.", "s": "2 quedas"},
	"limpos": {"n": 28, "a": "maos", "t": "Quero volume: vinte e oito golpes limpos.", "s": "28 golpes limpos"},
	"corpo": {"n": 8, "a": "potencia", "t": "Bate no corpo. Oito vezes, até ele dobrar.", "s": "8 golpes no corpo"},
	"pernas": {"n": 7, "a": "chutes", "t": "Sete chutes na perna e ele para de andar.", "s": "7 chutes na perna"},
	"em_pe": {"n": 0, "a": "def_queda", "t": "Hoje ninguém te põe no chão.", "s": "Nenhuma queda sofrida"},
	"limpo": {"n": 0, "a": "defesa", "t": "Acerta mais do que leva. Sai com a cara inteira.", "s": "Acertar mais do que levar"},
	"cedo": {"n": 0, "a": "qi", "t": "Tem mais luta hoje. Acaba antes do tempo e guarda o gás.", "s": "Acabar antes do gongo"},
	"cima": {"n": 90, "a": "por_cima", "t": "Um minuto e meio por cima. Pesa no quadril dele.", "s": "1:30 por cima"},
	"ataque": {"n": 2, "a": "finalizacao", "t": "Ataca a finalização duas vezes. Nem que não pegue.", "s": "2 ataques de finalização"},
}

## Trabalho de quem ainda não vive de luta: quanto paga por semana, o que tira do corpo, a fala.
const JOBS := {
	"entrega": {"n": "Entregas de bicicleta", "pay": 210.0, "cond": -3.0, "fx": {"gas": 0.8}, "t": "Chove, faz sol, a mochila não liga."},
	"porta": {"n": "Porta de casa noturna", "pay": 260.0, "cond": -5.0, "fx": {"sore": 1}, "t": "Fecha às quatro. O treino é às sete."},
	"aula": {"n": "Turma infantil da academia", "pay": 130.0, "cond": -1.0, "fx": {}, "t": "Quinze crianças e um apito."},
	"obra": {"n": "Obra com o tio", "pay": 240.0, "cond": -5.0, "fx": {"pow": 1.0}, "t": "Saco de cimento também é treino de força."},
	"nada": {"n": "Só treinar", "pay": 0.0, "cond": 1.0, "fx": {}, "t": "Dinheiro curto, corpo inteiro."},
}

const COACH_IN := {
	"inter": ["É um de cada lado e meia dúzia de gente olhando. Começo bom é assim.", "Ginásio pequeno, briga grande. Capricha."],
	"copa": ["Oito na chave, um dia só. Quem ganha a primeira luta com pressa paga na terceira.", "São três no mesmo dia. Administra o corpo."],
	"est": ["Aqui já tem gente com nome. Ganhou aqui, o Nacional te chama.", "Dois dias. Balança de manhã nos dois. Juízo no jantar."],
	"nac": ["Dezesseis melhores do país. Ninguém chega aqui por sorte.", "Três dias. O corpo de sexta é o que luta domingo."],
	"cont": ["Agora é a bandeira no peito. Uma luta por dia.", "Eles lutam diferente da gente. Estuda."],
	"mun": ["Quatro dias, quatro lutas, o mundo inteiro na chave.", "Daqui saem os contratos. E as histórias."],
}
const COACH_WIN := ["Boa. Agora esquece essa e vai comer.", "Limpo. Senta, respira, tem mais.", "É isso. Nada de comemorar com a perna.", "Ganhou. O corpo, me deixa ver o corpo."]
const COACH_LOSS := ["Levanta a cabeça. Eu vi coisa boa aí dentro.", "Dói hoje. Amanhã a gente assiste.", "Você não perdeu por falta de coragem."]
const COACH_KO := ["Fica sentad{o|a}. Olha para mim. Acabou por hoje e por umas semanas.", "Não levanta ainda. O médico vem até você."]
const PODIUM := {
	1: ["Ninguém te deu essa. Você foi buscar luta por luta.", "Guarda a medalha. A de amanhã não sabe que essa existe.", "Olha para cima quando tocar a música."],
	2: ["Prata ganha perdendo a última. É a que mais ensina.", "Ficou faltando uma. Eu sei qual."],
	3: ["Bronze se ganha com o corpo doendo. Põe no peito.", "Terceiro hoje. Tem gente que nunca subiu num caixote desses."],
}
const READY := {
	"cedo": ["Profissional? Você ainda fecha o olho quando o soco vem. Fica aqui mais um pouco.", "O amador é onde se erra de graça. Erra mais aqui."],
	"quase": ["Dá para encarar. Mas mais um campeonato te deixa pronto de verdade.", "Está batendo na porta. Eu esperaria uma medalha grande."],
	"pronto": ["Aqui você não aprende mais nada. Vamos assinar.", "Está pront{o|a}. Quem ficar com medo agora sou eu."],
}
## Quem assina, perde o direito de voltar: a frase é dita olho no olho.
const NO_RETURN := "Assinou a primeira bolsa, acabou o amador. Não tem volta."
