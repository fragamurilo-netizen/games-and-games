"""Gera data/detalhes.json: a vida de cada funcionário fora do cargo.

Gostos (com o que levam pra mesa e o que falam no café), manias (que mexem no que a pessoa
escolhe fazer), estado civil, filhos, bicho de estimação, como chega no trabalho, time,
café, comida, música e acessórios. scripts/sim/staff_gen.gd sorteia daqui; o editor de
funcionários (scripts/ui/npc_editor.gd) lista daqui. Times são inventados.

Rodar: python3 tools/content/gerar_detalhes.py
"""
import json
import pathlib

OUT = pathlib.Path(__file__).resolve().parents[2] / "data" / "detalhes.json"

# Rótulos das peças físicas com interação em scripts/office/desk_props.gd.
itens_mesa = {
    "biscoitos": "Pacote de biscoitos",
    "boneco": "Boneco",
    "brinquedo_pet": "Brinquedo de pet",
    "calculadora": "Calculadora",
    "camera": "Câmera fotográfica",
    "caneca": "Caneca",
    "caneca_cha": "Caneca de chá",
    "caneca_engracada": "Caneca estampada",
    "caneca_time": "Caneca de time",
    "cartao_postal": "Cartão-postal",
    "chaveiro": "Chaveiro",
    "copinhos": "Copinhos de café",
    "desenho_filho": "Desenho no biombo",
    "flamula_time": "Flâmula de time",
    "fone_grande": "Fone de ouvido",
    "foto_pet": "Foto do pet",
    "fotos_mural": "Mural de fotos",
    "garrafa_agua": "Garrafa de água",
    "garrafa_esporte": "Garrafa esportiva",
    "globo": "Globo terrestre",
    "jornal": "Jornal",
    "livros": "Livros",
    "miniatura_carro": "Carrinho em miniatura",
    "novelo": "Novelo de lã",
    "oculos_sol_mesa": "Óculos de sol",
    "palheta": "Palheta",
    "post_its": "Lembretes",
    "pote_marmita": "Marmita",
    "regador": "Regador",
    "shaker": "Coqueteleira",
    "suculentas": "Suculentas",
    "tenis_chao": "Tênis",
    "terco": "Terço",
    "versiculo": "Cartão com versículo"
}

gostos = [
    {"id": "corrida", "nome": "Corrida", "texto": "corre no parque antes do trabalho", "itens": ["garrafa_esporte", "tenis_chao"],
     "fala": ["Fiz 10 km no domingo!", "Tô treinando pra meia maratona.", "Acordei 5h pra correr. Tô morto(a)."]},
    {"id": "academia", "nome": "Academia", "texto": "não perde um treino na academia", "itens": ["shaker", "garrafa_esporte"],
     "fala": ["Hoje é dia de perna, socorro.", "Bati recorde no supino.", "Alguém quer whey?"]},
    {"id": "futebol", "nome": "Futebol", "texto": "joga bola toda quinta e não perde um jogo do time", "itens": ["flamula_time", "caneca_time"],
     "fala": ["Viu o jogo ontem?", "Juiz ladrão, de novo.", "Esse ano a gente sobe!"]},
    {"id": "games", "nome": "Videogame", "texto": "vira a noite jogando online", "itens": ["boneco", "fone_grande"],
     "fala": ["Zerei o jogo ontem às 3h.", "Alguém joga online hoje à noite?", "Perdi a ranqueada por um ponto."]},
    {"id": "leitura", "nome": "Leitura", "texto": "sempre tem um livro na bolsa", "itens": ["livros", "caneca_cha"],
     "fala": ["Terminei um livro incrível.", "Tô no meio de um suspense que não larga.", "Clube do livro é amanhã."]},
    {"id": "series", "nome": "Séries", "texto": "maratona série até de madrugada", "itens": ["caneca_engracada"],
     "fala": ["Sem spoiler, pelo amor!", "O final da temporada me destruiu.", "Que série vocês estão vendo?"]},
    {"id": "culinaria", "nome": "Cozinhar", "texto": "cozinha pra família no fim de semana e traz marmita caprichada", "itens": ["pote_marmita"],
     "fala": ["Fiz um risoto ontem que ficou bom demais.", "Trouxe bolo, pode pegar.", "Testei uma receita nova."]},
    {"id": "musica", "nome": "Música", "texto": "toca violão numa banda de fim de semana", "itens": ["fone_grande", "palheta"],
     "fala": ["Tem show nosso sábado, bora?", "Tô com essa música na cabeça o dia todo.", "Ensaiamos até meia-noite."]},
    {"id": "viagem", "nome": "Viagem", "texto": "junta cada centavo pra viajar", "itens": ["globo", "cartao_postal"],
     "fala": ["Já tô contando os dias pras férias.", "Achei passagem barata!", "Bora fazer uma trilha no feriado?"]},
    {"id": "plantas", "nome": "Plantas", "texto": "tem um apartamento que parece uma floresta", "itens": ["suculentas", "regador"],
     "fala": ["Minha costela-de-adão deu folha nova!", "Quem rega minha planta nas férias?", "Plantinha também tem sentimento."]},
    {"id": "fotografia", "nome": "Fotografia", "texto": "sai fotografando a cidade no fim de semana", "itens": ["camera", "fotos_mural"],
     "fala": ["Olha essa foto que eu fiz do pôr do sol.", "Comprei uma lente nova.", "A luz hoje tá perfeita."]},
    {"id": "religiao", "nome": "Igreja", "texto": "é firme na igreja e canta no coral", "itens": ["terco", "versiculo"],
     "fala": ["Fica com Deus.", "Domingo tem almoço lá na igreja.", "Tô orando por você."]},
    {"id": "balada", "nome": "Balada", "texto": "sai toda sexta e às vezes no meio da semana", "itens": ["oculos_sol_mesa", "garrafa_agua"],
     "fala": ["Ontem foi longe...", "Quem vai no rolê sexta?", "Preciso de uma água, urgente."]},
    {"id": "cachorros", "nome": "Bichos", "texto": "fala do bicho de estimação como se fosse filho", "itens": ["foto_pet", "brinquedo_pet"],
     "fala": ["Olha a carinha dele hoje de manhã!", "Meu bicho comeu meu chinelo.", "Fui no veterinário ontem."]},
    {"id": "investimentos", "nome": "Investimentos", "texto": "acompanha a bolsa no celular o dia inteiro", "itens": ["calculadora", "post_its"],
     "fala": ["O mercado tá louco hoje.", "Tô montando minha reserva.", "Juros compostos, gente. Juros compostos."]},
    {"id": "artesanato", "nome": "Crochê", "texto": "faz crochê no almoço e vende no fim de semana", "itens": ["novelo", "caneca_cha"],
     "fala": ["Tô fazendo uma manta nova.", "Quer que eu faça um pra você?", "Crochê acalma, juro."]},
    {"id": "carros", "nome": "Carros", "texto": "lava o carro todo sábado e entende de motor", "itens": ["miniatura_carro", "chaveiro"],
     "fala": ["Troquei o óleo sozinho(a).", "Esse barulho no carro não é normal.", "Já viu o carro novo da diretoria?"]},
    {"id": "politica", "nome": "Notícias", "texto": "lê o jornal inteiro e tem opinião sobre tudo", "itens": ["jornal", "caneca"],
     "fala": ["Viu a notícia de hoje?", "Esse país, viu...", "Tô acompanhando tudo."]},
]

manias = [
    {"id": "cafe_toda_hora", "nome": "Café toda hora", "texto": "toma café de hora em hora", "bonus": {"cafe": 0.55}, "eu": "Sem café de hora em hora eu não funciono."},
    {"id": "fumante", "nome": "Fumante", "texto": "fuma e some pra fora de tempos em tempos", "bonus": {"fumar": 1.2}, "fuma": True, "eu": "Eu sei que devia parar de fumar. Um dia eu paro."},
    {"id": "organizado", "nome": "Mesa impecável", "texto": "deixa a mesa impecável e fica nervoso(a) com bagunça", "bonus": {"trabalhar": 0.1}, "mesa": "arrumada", "eu": "Não consigo trabalhar com a mesa bagunçada, me dá aflição."},
    {"id": "bagunceiro", "nome": "Mesa bagunçada", "texto": "vive numa montanha de papel", "bonus": {}, "mesa": "baguncada", "eu": "Minha mesa é bagunçada, mas eu acho tudo, juro."},
    {"id": "fofoqueiro", "nome": "Fofoca", "texto": "sabe da vida de todo mundo", "bonus": {"conversar": 0.4}, "eu": "Se acontece alguma coisa aqui, eu sou o(a) primeiro(a) a saber."},
    {"id": "celular", "nome": "Celular", "texto": "não larga o celular", "bonus": {"enrolar": 0.45}, "eu": "Tá, eu olho muito o celular. Mas é coisa importante!"},
    {"id": "pontual", "nome": "Pontualidade", "texto": "chega sempre antes de todo mundo", "bonus": {}, "chegada": -0.6, "eu": "Gosto de chegar cedo, com o escritório vazio."},
    {"id": "atrasado", "nome": "Atrasos", "texto": "chega atrasado(a) e jura que foi o trânsito", "bonus": {}, "chegada": 0.7, "eu": "Juro que o trânsito tá cada dia pior."},
    {"id": "workaholic", "nome": "Workaholic", "texto": "esquece de almoçar trabalhando", "bonus": {"trabalhar": 0.35, "almocar": -0.4}, "saida": 1.0, "eu": "Almoço? Esqueci de novo."},
    {"id": "hidratado", "nome": "Garrafa d'água", "texto": "anda com uma garrafa de 2 litros", "bonus": {"agua": 0.5, "banheiro": 0.25}, "eu": "Dois litros de água por dia, no mínimo."},
    {"id": "beliscador", "nome": "Belisca", "texto": "tem sempre um biscoito na gaveta", "bonus": {"cafe": 0.2}, "itens": ["biscoitos"], "eu": "Quer biscoito? Sempre tenho na gaveta."},
    {"id": "sinuqueiro", "nome": "Sinuca", "texto": "não resiste a uma partida de sinuca", "bonus": {"sinuca": 0.7}, "eu": "Uma partidinha de sinuca rápida não mata ninguém."},
    {"id": "reunioes", "nome": "Ama reunião", "texto": "marca reunião pra tudo", "bonus": {"reuniao_rapida": 0.6}, "eu": "Acho que isso merece uma reunião."},
    {"id": "silencioso", "nome": "Fone no ouvido", "texto": "trabalha de fone e mal fala com ninguém", "bonus": {"conversar": -0.4, "trabalhar": 0.15}, "itens": ["fone_grande"], "eu": "Desculpa, tava de fone. Prefiro trabalhar quieto(a)."},
]

estado_civil = {
    "separado": "separado(a)", "noivo": "noivo(a)",
    "solteiro": "solteiro(a)", "namorando": "namorando", "casado": "casado(a)", "divorciado": "divorciado(a)", "viuvo": "viúvo(a)",
}

pets = [
    {"tipo": "cachorro", "nomes": ["Thor", "Mel", "Pipoca", "Bob", "Luna", "Paçoca", "Fred", "Nina", "Toddy", "Bolinha"]},
    {"tipo": "gato", "nomes": ["Frajola", "Mia", "Salem", "Tigrão", "Amora", "Garfield", "Mingau", "Lua"]},
    {"tipo": "calopsita", "nomes": ["Kiwi", "Piu", "Sol"]},
    {"tipo": "peixe", "nomes": ["Nemo", "Dourado"]},
]

transportes = [
    {"id": "metro", "nome": "Metrô", "texto": "vem de metrô, lotado", "atraso": 0.15, "eu": "Venho de metrô, espremido(a) igual sardinha."},
    {"id": "onibus", "nome": "Ônibus", "texto": "pega dois ônibus", "atraso": 0.45, "eu": "Pego dois ônibus pra chegar aqui."},
    {"id": "carro", "nome": "Carro", "texto": "vem de carro e reclama do trânsito", "atraso": 0.35, "eu": "Venho de carro. O trânsito tá um inferno."},
    {"id": "bike", "nome": "Bicicleta", "texto": "vem de bicicleta, chova ou faça sol", "atraso": 0.1, "eu": "Venho de bicicleta, chova ou faça sol."},
    {"id": "ape", "nome": "A pé", "texto": "mora perto e vem a pé", "atraso": 0.05, "eu": "Moro aqui perto, venho a pé."},
    {"id": "app", "nome": "Carro de aplicativo", "texto": "vem de carro de aplicativo", "atraso": 0.25, "eu": "Venho de carro de aplicativo, sai caro mas é o jeito."},
    {"id": "moto", "nome": "Moto", "texto": "vem de moto, capacete na mão", "atraso": 0.1, "eu": "Venho de moto, é o único jeito de fugir do trânsito."},
]

# times inventados, com as cores (flâmula, caneca)
times = [
    {"nome": "Atlético Serrano", "cores": ["#c0392b", "#1c1c1c"]},
    {"nome": "Esporte Clube Litoral", "cores": ["#1f618d", "#ffffff"]},
    {"nome": "Unidos da Vila", "cores": ["#1e8449", "#ffffff"]},
    {"nome": "Real Paulistano", "cores": ["#1c1c1c", "#ffffff"]},
    {"nome": "Ferroviário do Norte", "cores": ["#7d3c98", "#f1c40f"]},
    {"nome": "Sport Planalto", "cores": ["#e67e22", "#1c1c1c"]},
    {"nome": "não liga pra futebol", "cores": []},
]

cafe = ["puro, sem açúcar", "com leite e muito açúcar", "só chá de camomila", "pingado", "expresso duplo", "não toma café, só água", "cappuccino de máquina", "descafeinado, por ordem médica"]
comidas = ["feijoada", "sushi", "pizza de calabresa", "lasanha da mãe", "churrasco", "salada, jura", "pastel de feira", "comida árabe", "strogonoff", "tapioca", "moqueca", "hambúrguer"]
musicas = ["sertanejo", "rock", "pagode", "MPB", "funk", "pop", "gospel", "samba", "eletrônica", "forró", "rap", "jazz"]

# acessórios que o corpo desenha (scripts/actors/human_builder.gd, _acessorios)
acessorios = {
    "relogio": {"nome": "Relógio", "chance": {"m": 0.55, "f": 0.35}},
    "brincos": {"nome": "Brincos", "chance": {"m": 0.04, "f": 0.7}},
    "colar": {"nome": "Colar", "chance": {"m": 0.08, "f": 0.45}},
    "pulseira": {"nome": "Pulseira", "chance": {"m": 0.12, "f": 0.4}},
    "anel": {"nome": "Aliança", "chance": {"m": 0.0, "f": 0.0}},
    "cracha": {"nome": "Crachá", "chance": {"m": 0.5, "f": 0.5}},
    "gravata": {"nome": "Gravata", "chance": {"m": 0.0, "f": 0.0}},
    "headset": {"nome": "Headset", "chance": {"m": 0.0, "f": 0.0}},
    "batom": {"nome": "Batom", "chance": {"m": 0.0, "f": 0.45}},
}

OUT.write_text(json.dumps({
    "_doc": "Vida fora do cargo de cada funcionário: gostos (texto, falas no café e itens que levam pra mesa), manias (bônus no peso das atividades de atividades.json, chegada e saída em horas), estado civil, bichos, transporte (atraso: desvio da chegada em horas), times inventados, café, comida, música e acessórios do corpo. Gerado por tools/content/gerar_detalhes.py.",
    "itens_mesa": itens_mesa,
    "gostos": gostos, "manias": manias, "estado_civil": estado_civil, "pets": pets, "transportes": transportes,
    "times": times, "cafe": cafe, "comidas": comidas, "musicas": musicas, "acessorios": acessorios,
}, ensure_ascii=False, indent=1), encoding="utf-8")
print("ok", OUT)
