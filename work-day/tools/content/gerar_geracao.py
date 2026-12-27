#!/usr/bin/env python3
"""Gera data/geracao.json: nomes, histórias, capítulos, segredos e guarda-roupa usados para
completar o elenco de cada empresa (scripts/sim/staff_gen.gd). Todo o elenco é adulto."""
import json, pathlib

OUT = pathlib.Path(__file__).resolve().parents[2] / "data" / "geracao.json"

nomes_f = ["Ana", "Beatriz", "Carla", "Daniela", "Eduarda", "Fernanda", "Gabriela", "Helena", "Isabela", "Jéssica",
    "Karina", "Larissa", "Mariana", "Natália", "Olívia", "Paula", "Raquel", "Sabrina", "Tatiane", "Vanessa", "Yasmin",
    "Aline", "Bianca", "Cíntia", "Débora", "Elaine", "Flávia", "Giovana", "Ingrid", "Joana", "Letícia", "Mônica",
    "Priscila", "Rafaela", "Simone", "Thaís", "Viviane", "Luana", "Kelly", "Rosângela", "Cláudia", "Michele"]
nomes_m = ["André", "Bruno", "Caio", "Daniel", "Eduardo", "Felipe", "Gustavo", "Henrique", "Igor", "João", "Kleber",
    "Leonardo", "Mateus", "Nelson", "Otávio", "Pedro", "Rafael", "Samuel", "Tiago", "Vinícius", "Wesley", "Alex",
    "Bernardo", "César", "Douglas", "Emerson", "Fábio", "Gilberto", "Hugo", "Ivan", "Jorge", "Luiz", "Marcos",
    "Nícolas", "Paulo", "Renan", "Rodrigo", "Sandro", "Vitor", "Wagner", "Jefferson", "Ricardo"]
sobrenomes = ["Silva", "Santos", "Oliveira", "Souza", "Rodrigues", "Ferreira", "Alves", "Pereira", "Lima", "Gomes",
    "Costa", "Ribeiro", "Martins", "Carvalho", "Araújo", "Melo", "Barbosa", "Cardoso", "Rocha", "Dias", "Nascimento",
    "Andrade", "Moreira", "Nunes", "Marques", "Machado", "Mendes", "Freitas", "Cavalcanti", "Monteiro", "Moura",
    "Teixeira", "Campos", "Vieira", "Batista", "Pinto", "Correia", "Fonseca", "Tavares", "Prado", "Siqueira", "Queiroz"]

# Histórias em três pedaços: de onde veio, a vida hoje e o que quer. Escritas sem gênero.
origem = [
    "Cresceu em {cidade}, primeira pessoa da família a terminar uma faculdade.",
    "Veio de {cidade} com duas malas e o contato de um primo.",
    {"texto": "Nasceu e cresceu na zona leste, dois ônibus e um metrô até aqui.", "vida_fixa": {"transporte": "onibus"}},
    "Filho(a) de comerciantes de {cidade}, aprendeu a negociar no balcão da loja do pai.",
    "Trabalhou seis anos em outra área antes de cair de paraquedas nesta.",
    "Fez faculdade particular com bolsa e ainda paga o resto do crédito estudantil.",
    "Passou dois anos fora do país lavando prato e voltou falando inglês.",
    "Saiu de uma empresa grande depois de um burnout e jurou que nunca mais.",
    {"texto": "Começou como freelancer e só aceitou carteira assinada quando o filho nasceu.", "vida_fixa": {"filhos": 1}},
    "É de {cidade} e ainda vai para lá todo feriado.",
    "Foi atleta na adolescência; o joelho decidiu a carreira por ele(a).",
    "Entrou aqui por indicação e passou o primeiro ano provando que não era só isso.",
]
cidades = ["Recife", "Belo Horizonte", "Londrina", "Manaus", "Salvador", "Juiz de Fora", "Campina Grande", "Porto Alegre",
    "Goiânia", "Ribeirão Preto", "Fortaleza", "Joinville", "Teresina", "Santos", "Cuiabá", "Natal"]
vida = [
    {"texto": "Mora sozinho(a) numa quitinete e tem um gato que se chama Contrato.", "vida_fixa": {"estado_civil": "solteiro", "pet": {"tipo": "gato", "nome": "Contrato"}}},
    {"texto": "Casado(a), dois filhos pequenos e zero horas de sono.", "vida_fixa": {"estado_civil": "casado", "filhos": 2}},
    "Divide apartamento com três amigos da faculdade e jura que é temporário.",
    "Cuida da mãe, que mora junto desde a cirurgia.",
    {"texto": "Acabou de terminar um noivado de sete anos.", "vida_fixa": {"estado_civil": "solteiro"}},
    "Faz faculdade à noite e chega em casa depois da meia-noite.",
    "Tem uma banda de garagem que ensaia toda quinta.",
    "Corre maratona e fala disso mais do que deveria.",
    "Está pagando um apartamento na planta que ainda nem tem fundação.",
    "Vende doce no fim de semana para fechar o mês.",
    {"texto": "Separou no ano passado e divide a guarda do filho.", "vida_fixa": {"estado_civil": "separado", "filhos": 1}},
    {"texto": "Mora com o namorado(a) num apartamento pequeno demais para os dois cachorros.", "vida_fixa": {"estado_civil": "namorando", "pet": {"tipo": "cachorro", "nome": "Mel"}}},
    "Voltou a morar com os pais para juntar dinheiro.",
    {"texto": "Está planejando o casamento e já brigou com metade da família por causa da lista.", "vida_fixa": {"estado_civil": "noivo"}},
]
quer = [
    "Quer ser promovido(a) antes dos trinta e cinco.",
    "Quer estabilidade. Não pede muito além disso.",
    "Sonha em abrir o próprio negócio e guarda cada centavo para isso.",
    "Quer um chefe que não grite. Já teve vários.",
    "Só quer sair no horário pelo menos três vezes por semana.",
    "Está aqui pelo salário e não finge que é por outra coisa.",
    "Quer aprender tudo o que puder antes de ir para uma empresa maior.",
    "Quer ser reconhecido(a). Um elogio na frente dos outros vale mais que aumento.",
    "Quer juntar para um intercâmbio no ano que vem.",
    "Pensa em mudar de área, mas tem medo de começar do zero.",
]

# Capítulos: cada pessoa recebe um tema, contado aos poucos conforme confia mais no chefe.
capitulos = {
    "dinheiro": ["Comenta, rindo de nervoso, que o cartão está no limite desde março.",
                 "Confessa que pegou empréstimo consignado para pagar outro empréstimo.",
                 "Pergunta, baixinho, se dá para adiantar parte do salário. Não pediria se não estivesse no fundo do poço."],
    "familia": ["Mostra uma foto do filho no celular e fica bem mais leve falando dele.",
                "Conta que o filho está com problema na escola e que chegou atrasado(a) por causa de reunião com a diretora.",
                "Admite que vai precisar sair mais cedo duas vezes por semana por uns meses. Está com medo de pedir."],
    "saude": ["Diz que tem dormido mal e que o café já não faz efeito.",
              "Conta que começou terapia faz pouco tempo e que está ajudando.",
              "Fala que a médica pediu para pegar mais leve. Não sabe como fazer isso aqui dentro."],
    "carreira": ["Pergunta o que você acha do trabalho dele(a). Parece querer ouvir a verdade.",
                 "Conta que está fazendo um curso escondido, à noite, para trocar de área.",
                 "Diz que recebeu uma proposta. Quer ficar, mas quer um motivo para isso."],
    "amor": ["Comenta que o fim de semana foi ótimo e não explica por quê, só sorri.",
             "Confessa que está saindo com alguém daqui do escritório. Não diz quem.",
             "Conta quem é. Pede pelo amor de Deus para você não falar nada para ninguém."],
    "sonho": ["Mostra uns desenhos que faz no tempo livre. São bons de verdade.",
              "Diz que está montando um projeto paralelo nos fins de semana.",
              "Conta que o projeto paralelo está começando a dar dinheiro. Ainda não sabe o que fazer com isso."],
    "luto": ["Comenta que perdeu o avô no começo do ano e que ainda pensa nele todo dia.",
             "Diz que o avô foi quem pagou o primeiro curso dele(a). Que tudo começou ali.",
             "Fica emocionado(a) e agradece por você ter parado para ouvir. Ninguém aqui tinha perguntado."],
    "vicio": ["Conta das festas do fim de semana como se fossem uma aventura.",
              "Admite que a segunda-feira tem sido difícil. Muito difícil.",
              "Pede ajuda. Diz que quer parar de beber e não sabe por onde começar."],
}

# Segredos que o chefe pode descobrir pela fofoca, por eventos ou por confronto.
segredos = [
    {"id": "entrevista", "texto": "{nome} está fazendo entrevistas em outras empresas no horário de almoço.", "quando": "t_lealdade < 0.55"},
    {"id": "freela", "texto": "{nome} pega freela de clientes da própria empresa por fora.", "quando": "t_etica < 0.45"},
    {"id": "atestado", "texto": "{nome} comprou um atestado médico para emendar o feriado.", "quando": "t_etica < 0.5"},
    {"id": "ponto", "texto": "{nome} pede para um colega bater o ponto quando chega atrasado(a).", "quando": "t_disciplina < 0.45"},
    {"id": "curriculo", "texto": "{nome} mentiu no currículo sobre a pós-graduação.", "quando": "t_orgulho > 0.55"},
    {"id": "caso_colega", "texto": "{nome} está tendo um caso com alguém casado do escritório.", "quando": "t_romantismo > 0.6"},
    {"id": "dorme", "texto": "{nome} dorme no banheiro depois do almoço, todo dia, uns vinte minutos.", "quando": "t_excessos > 0.5"},
    {"id": "senha", "texto": "{nome} usa a senha de um colega para acessar o sistema financeiro.", "quando": "t_etica < 0.4"},
    {"id": "aposta", "texto": "{nome} aposta em site de jogo no computador da empresa.", "quando": "t_excessos > 0.6"},
    {"id": "vazou", "texto": "{nome} vazou uma informação de cliente para um amigo de outra empresa.", "quando": "t_etica < 0.35"},
    {"id": "reembolso", "texto": "{nome} infla notas de reembolso de táxi e almoço com cliente.", "quando": "t_etica < 0.45"},
    {"id": "desvia_material", "texto": "{nome} leva material de escritório para casa toda semana.", "quando": "t_etica < 0.55"},
    {"id": "fala_mal", "texto": "{nome} tem um grupo de mensagens só para falar mal de você.", "quando": "t_lealdade < 0.45"},
    {"id": "gravando", "texto": "{nome} grava as reuniões no celular sem avisar ninguém.", "quando": "t_orgulho > 0.5"},
    {"id": "dividas", "texto": "{nome} tem o nome no SPC e cobrador ligando no ramal.", "quando": "t_excessos > 0.45"},
]

# Guarda-roupa por estilo do cargo. Os nomes casam com data/clothes.json.
estilos = {
    "casual": {"m": {"blusa": ["camiseta", "camiseta_longa", "camisa_polo", "moletom", "camisa_curta", "camisa"],
                     "calca": ["calca_jeans", "calca_jeans", "calca_jeans", "calca_social"],
                     "calcado": ["tenis", "tenis", "sapatenis", "bota"]},
               "f": {"blusa": ["baby_look", "camiseta", "camisa", "blusa_social", "moletom", "vestido", "camiseta_longa"],
                     "calca": ["calca_jeans", "calca_jeans", "saia_rodada", "legging", "saia_longa"],
                     "calcado": ["tenis", "sapatilha", "sandalia", "bota"]}},
    "social": {"m": {"blusa": ["camisa", "camisa", "camisa_curta", "camisa_polo"],
                     "calca": ["calca_social", "calca_social", "calca_jeans"],
                     "calcado": ["sapato", "sapato", "sapatenis"], "cinto": True},
               "f": {"blusa": ["blusa_social", "camisa", "vestido", "blusa_social"],
                     "calca": ["calca_social", "saia_social", "calca_social"],
                     "calcado": ["salto", "sapatilha", "salto"]}},
    "formal": {"m": {"blusa": ["camisa"], "calca": ["calca_social"], "calcado": ["sapato"], "cinto": True},
               "f": {"blusa": ["blusa_social", "camisa", "vestido"], "calca": ["saia_social", "calca_social"], "calcado": ["salto", "salto", "sapatilha"]}},
    "uniforme": {"m": {"blusa": ["camisa_polo"], "calca": ["calca_jeans", "calca_social"], "calcado": ["tenis", "sapatenis"], "cor_fixa": "#1f618d"},
                 "f": {"blusa": ["camisa_polo", "baby_look"], "calca": ["calca_jeans", "legging"], "calcado": ["tenis", "sapatilha"], "cor_fixa": "#1f618d"}},
}
cores_roupa = {
    "casual": ["#2c3e50", "#c0392b", "#27ae60", "#f1c40f", "#8e44ad", "#ecf0f1", "#1c1c1c", "#16a085", "#7f8c8d", "#a9cce3", "#1a5276"],
    "social": ["#f4efe6", "#a9cce3", "#ecf0f1", "#d6eaf8", "#1c2833", "#5d6d7e", "#7d3c98", "#e8daef"],
    "formal": ["#ffffff", "#f4efe6", "#d6eaf8", "#1c2833", "#2e2e2e"],
    "uniforme": ["#1f618d"],
}
cores_calca = ["#1c2833", "#2c3e50", "#34495e", "#1c1c1c", "#5d6d7e", "#4a3b2c", "#7f8c8d", "#2a3442"]
peles = ["#f3d3be", "#f0c9a8", "#e8bfa0", "#dcae8a", "#d9a582", "#c68a63", "#b07850", "#94603f", "#7a4b30", "#603a25", "#4a2c1d"]
cabelo_cores = ["#1b1410", "#1b1410", "#2b1d15", "#3d2a1d", "#5a3c26", "#7a5232", "#a0703c", "#c9a36a", "#8b3a1a"]
grisalho = ["#8a8580", "#b8b4ad", "#d5d2cc"]

OUT.write_text(json.dumps({
    "_doc": "Matéria-prima para completar o elenco de cada empresa (scripts/sim/staff_gen.gd). Cargos, salários e faixas de habilidade vêm de empresas.json. Todo o elenco é adulto: idade mínima 22. Gerado por tools/content/gerar_geracao.py.",
    "nomes_f": nomes_f, "nomes_m": nomes_m, "sobrenomes": sobrenomes,
    "cidades": cidades, "origem": origem, "vida": vida, "quer": quer,
    "capitulos": capitulos, "segredos": segredos,
    "estilos": estilos, "cores_roupa": cores_roupa, "cores_calca": cores_calca,
    "peles": peles, "cabelo_cores": cabelo_cores, "grisalho": grisalho,
}, ensure_ascii=False, indent=1), encoding="utf-8")
print("ok", OUT)
