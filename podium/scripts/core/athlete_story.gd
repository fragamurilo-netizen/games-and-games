extends RefCounted
## Textos ficcionais da ficha. A história, a motivação e a fala da
## lembrança vêm do mesmo episódio. A especialidade muda com a prova.
## As escolhas usam a identidade do atleta, sem sorteios da partida.

# Cada fase tem histórias próprias. Nenhum texto pressupõe medalhas,
# resultados anteriores ou uma edição específica dos Jogos.
const START := [
	["Guardou a ficha de inscrição que a irmã preencheu na cozinha. O papel ainda tem uma mancha de café.", "Quer voltar à escola e contar à turma como foi vestir a camisa da seleção.", "Minha irmã guardou até a caneta daquele dia."],
	["No clube, entrava pela porta dos fundos para ajudar a avó na cantina. Foi ali que conheceu a primeira treinadora.", "Quer que a avó veja da arquibancada o que começou nos intervalos do almoço.", "Hoje é a vez da minha avó sentar e ver tudo."],
	["Perdeu a primeira seletiva por pouco. Colou o resultado na porta do quarto e marcou a data da próxima.", "Quer descobrir se consegue arriscar em competição o que já acerta nos treinos.", "Sei até hoje o número que faltou naquela seletiva."],
	["Na viagem de estreia, gravou um áudio por dia para a turma da escola. A tradição pegou.", "Quer gravar a próxima mensagem no meio da torcida, com a bandeira nas costas.", "Hoje eu deixo o som da arquibancada falar por mim."],
	["Acompanhava o irmão nos treinos e imitava o aquecimento do lado de fora. Um dia, a turma abriu espaço.", "Quer que o irmão receba a primeira foto dos Jogos, ainda com o uniforme novo.", "Meu irmão ainda confere se eu aqueci direito."],
	["Fez a primeira viagem sem a família para disputar um torneio regional. Dividiu o lanche com quem acabaria na final.", "Quer se tornar uma referência para a turma que viaja pela primeira vez.", "Trouxe lanche a mais. Sempre tem alguém com fome."],
	["Um cartaz na biblioteca anunciava treinos de graça aos sábados. No primeiro dia, chegou uma hora antes.", "Quer ajudar a manter os sábados gratuitos para a próxima turma.", "Aquele cartaz ainda está lá, meio torto."],
	["O pai filmava os treinos com o celular apoiado numa garrafa. Os dois ainda reveem os vídeos aos domingos.", "Quer comparar a gravação dos Jogos com a do primeiro treino.", "Dessa vez meu pai pode largar o celular e torcer."],
	["Aprendeu no clube da escola. Quando a turma acabou, juntou três colegas e convenceu a professora a continuar.", "Quer levar a professora a um treino da seleção depois dos Jogos.", "A professora ainda manda eu me divertir lá dentro."],
	["No primeiro mês longe de casa, aprendeu a cozinhar por chamada de vídeo com o avô.", "Quer voltar com uma história boa para contar no próximo almoço de família.", "Meu avô só quer saber se eu comi direito."],
	["Fez a lição de casa no ônibus entre a escola e o clube por dois anos. O motorista virou torcedor.", "Quer levar a medalha no ônibus da antiga linha e mostrar a quem ajudou.", "Até o pessoal da minha linha vai assistir."],
	["Aos onze anos, inventou com a melhor amiga uma cerimônia de premiação no quintal. As medalhas eram de papel.", "Quer repetir a foto daquele dia com uma medalha dos Jogos.", "Minha primeira medalha foi feita com tesoura sem ponta."],
	["Ao mudar de escola, entrou no time para fazer amigos. No fim do semestre já organizava os treinos de sábado.", "Quer reunir a primeira turma no clube quando voltar dos Jogos.", "O grupo da escola acordou antes de mim."],
	["O primeiro uniforme era tão grande que a vizinha precisou ajustar a barra. A costura ainda está lá.", "Quer trocar o uniforme antigo por uma camisa da seleção na vitrine da vizinha.", "Minha vizinha vai conferir a costura pela televisão."],
	["Ganhou uma bolsa de transporte aos quinze anos. Até então, perdia o treino sempre que chovia forte.", "Quer atrair mais bolsas para quem mora longe do centro de treinamento.", "Hoje eu cheguei cedo e ainda olhei a previsão do tempo."],
	["Na primeira viagem da equipe, dividiu um quarto com a atleta mais velha da delegação. Conversaram até amanhecer.", "Quer repetir em competição o desempenho que garantiu a vaga na seleção.", "Na estreia eu nem dormi. Hoje eu até sonhei."],
	["Descobriu o esporte numa colônia de férias. A última atividade da semana virou o compromisso de toda quarta.", "Quer levar a bandeira da seleção à próxima turma de férias.", "Eu contava os dias pra chegar quarta-feira."],
	["Aprendeu a treinar com uma turma dois anos mais velha. Só percebeu a diferença na primeira inscrição.", "Quer levar o ritmo dos treinos da equipe para a estreia nesta arena.", "Se eu acompanhar o pessoal lá de casa, vai dar certo."],
]

const PRIME := [
	["Durante um ano, dividiu o aluguel com três colegas de clube. Até hoje decidem a escala da louça no par ou ímpar.", "Quer que a primeira ligação depois da prova seja para a casa onde tudo começou.", "Se eu ganhar, será que me livram da louça?"],
	["Em uma temporada sem patrocínio, montou o próprio roteiro de viagens. Aprendeu a dormir em ônibus noturno.", "Quer bancar a viagem de uma jovem promessa do clube para a próxima seletiva.", "Hoje eu consegui dormir oito horas numa cama."],
	["Trocou de treinador depois de uma temporada irregular. Levou meses para pedir uma pausa sem se sentir em dívida.", "Quer competir com energia até o fim e confiar no novo plano de descanso.", "Essa semana, descansar foi a parte difícil."],
	["Costumava apagar os vídeos das derrotas. Hoje guarda um trecho de cada uma e escreve o que faria diferente.", "Quer reconhecer a hora de mudar de plano antes que a chance passe.", "Já vi esse filme. Desta vez eu sei onde estou."],
	["No clube, gravou descrições dos treinos para uma tia com deficiência visual. Agora a equipe inteira participa.", "Quer descrever para a tia a sensação de subir ao pódio.", "Minha tia vai querer saber até como cheira o lugar."],
	["Estudou fisioterapia em meio a dois ciclos de competições. Fez estágio no clube onde aprendeu a treinar.", "Quer testar a rotina de recuperação que montou com os antigos colegas.", "Hoje o despertador ficou em casa. Dormi até a hora certa."],
	["Voltou a treinar com a primeira técnica depois de passar dois anos fora. Ela ainda usa o mesmo caderno de capa verde.", "Quer dar à técnica uma página que valha a pena guardar.", "Quero espiar o que ela escreveu hoje."],
	["Quando o clube ficou sem sede por seis meses, ajudou a negociar horários com três equipes da região.", "Quer usar a visibilidade dos Jogos para abrir mais vagas no clube.", "Hoje tem gente de quatro clubes torcendo por mim."],
	["A primeira convocação chegou no meio de um turno na padaria da família. A mãe escreveu a data no saco de pão.", "Quer voltar à padaria com uma história que os clientes ainda não conheçam.", "Minha mãe já deve ter contado pra fila inteira."],
	["Um empate na seletiva regional mudou a rotina de treino. Agora termina cada sessão com uma tentativa sob pressão.", "Quer chegar ao momento decisivo com a cabeça no movimento seguinte.", "Treinei muito pra gostar desse frio na barriga."],
	["Por dois anos, deu aulas de manhã e treinou à tarde. Recebe mensagens da antiga turma antes de toda competição.", "Quer mostrar à turma que dá para progredir mesmo depois de um ano difícil.", "Meus alunos vão corrigir a minha postura. Pode apostar."],
	["Conheceu a atual parceira de treinos numa seletiva. Depois de anos de rivalidade, passaram a dividir os vídeos.", "Quer acertar a sequência que as duas equipes estudaram por meses.", "Tem uma pessoa na torcida que sabe onde olhar."],
	["Na primeira concentração da seleção, fez amizade com a roupeira. As duas famílias passam o réveillon juntas.", "Quer dar à roupeira a camisa usada no dia mais importante da temporada.", "A melhor parte desse uniforme é quem cuidou dele."],
	["Passou uma temporada longe dos boletins de desempenho. Voltou a consultar os números depois de encontrar o ritmo.", "Quer confiar no que sente durante a disputa antes de olhar o placar.", "Meu relógio fica com a equipe hoje."],
	["Mudou de clube para ficar mais perto de casa. A hora que passava no trânsito agora é de treino com a base.", "Quer aproveitar os Jogos para conhecer quem trabalha com formação em outros países.", "A turma do primeiro horário está de olho em mim."],
	["Estudou nutrição à noite e transformou a cozinha de casa em ponto de encontro depois do treino.", "Quer reunir a equipe para um jantar de comemoração na volta.", "A sobremesa já está escolhida faz tempo."],
	["Viajava como reserva e filmava o aquecimento para a comissão. Ainda enquadra a arena com as mãos ao chegar.", "Quer mostrar o que aprendeu nos anos em que acompanhou a equipe de fora.", "Hoje eu vou aparecer do outro lado da câmera."],
	["Fez o curso de arbitragem do clube para entender uma decisão de que discordava. Acabou ficando até o fim.", "Quer executar o que treinou sem ceder uma única chance por descuido.", "Agora eu leio o regulamento antes de reclamar."],
	["A primeira grande viagem coincidiu com a formatura na faculdade. Recebeu o diploma pelo correio, na concentração.", "Quer que os colegas de turma estejam juntos para acompanhar a final.", "Hoje a turma fez chamada. Só faltou meu nome."],
	["Voltou à equipe depois de dois anos trabalhando na oficina da família. O irmão assumiu os turnos de sábado.", "Quer dar ao irmão a chance de viajar para a próxima competição.", "No sábado que vem sou eu que abro a oficina."],
	["A equipe perdeu a conexão na volta de uma competição. Foi no aeroporto que nasceu o grupo de estudos do clube.", "Quer levar novas ideias de treino para as reuniões de segunda-feira.", "Meu caderno já tem três páginas só de perguntas."],
	["Depois de anos de treino individual, passou a dividir as sessões com atletas de outras modalidades.", "Quer ver se a rotina de concentração que aprendeu com a equipe funciona sob pressão.", "Peguei emprestado um ritual de outro esporte."],
	["Gravou a primeira convocação na caixa postal do celular e ouve a mensagem a cada início de temporada.", "Quer receber de novo a ligação, desta vez com a missão de liderar o grupo.", "Ainda sei o recado inteiro de cor."],
	["Depois de uma final difícil, começou a treinar com o som da arquibancada nas caixas do clube.", "Quer manter a concentração quando o público reagir no meio da disputa.", "Na gravação o barulho nunca vinha desse lado."],
]

const LATER := [
	["Guardou os diários de treino desde a adolescência. Hoje anota primeiro como dormiu e só depois o resultado.", "Quer sustentar a regularidade que encontrou ao reduzir o volume de treino.", "Antigamente eu pulava a página do descanso."],
	["Acompanhou cinco turmas de iniciantes no clube. A primeira já começa a disputar vagas na seleção.", "Quer dividir uma convocação com alguém que recebeu no primeiro treino.", "A turma lá de baixo já está me dando trabalho."],
	["Passou uma temporada inteira longe do circuito para cuidar da família. Voltou aos poucos, dois dias por semana.", "Quer fechar essa volta com uma apresentação que a família possa ver de perto.", "Foram muitos treinos de vinte minutos pra chegar aqui."],
	["Aprendeu a editar vídeos para ajudar a equipe. Hoje reconhece pelo som quando um movimento sai no tempo certo.", "Quer sair da competição com uma sequência para usar nas próximas aulas.", "O pessoal vai pedir o vídeo sem a narração."],
	["O primeiro treinador se aposentou. Toda sexta-feira, os dois caminham juntos e conversam sobre a próxima prova.", "Quer ter uma boa resposta quando ele perguntar o que ainda dá para aprender.", "A conversa de sexta vai render."],
	["Por anos, fez questão de encerrar todos os treinos por último. Hoje reserva as tardes de domingo para a filha.", "Quer levar a filha ao lugar onde aprendeu a competir, com uma medalha na mão.", "Minha filha pediu um aceno. Tomara que ela veja."],
	["Treinou em três cidades antes de voltar ao clube de origem. Ainda reconhece pelo barulho o portão que abre de manhã.", "Quer deixar no clube um grupo de treino que continue depois da aposentadoria.", "Prometi abrir o portão amanhã cedo."],
	["No começo da carreira, dependia de uma carona para chegar ao treino. Agora dirige a van do clube nas viagens curtas.", "Quer que a próxima geração tenha transporte para competir o ano inteiro.", "O banco da frente da van já virou meu escritório."],
	["Depois de uma lesão, reaprendeu a treinar em sessões curtas. Ainda guarda a primeira planilha da recuperação.", "Quer voltar a competir por prazer e sentir que pode confiar no próprio corpo.", "A primeira meta da planilha era subir uma escada."],
	["Na seleção, virou a pessoa que recebe quem acaba de chegar. Sempre separa um lugar à mesa para a primeira viagem.", "Quer que os estreantes vejam de perto como se lida com a pressão dos Jogos.", "Hoje alguém guardou lugar pra mim no café."],
	["A mãe acompanhava os resultados pelo rádio. Agora grava a própria narração e manda para a família.", "Quer ouvir a voz da mãe anunciando o nome que aparece no alto do placar.", "Em casa a transmissão tem uma narradora só nossa."],
	["Quase encerrou a carreira ao fim da última temporada. Um convite para treinar com a base trouxe de volta a vontade.", "Quer descobrir até onde chega com a equipe que ajudou a formar.", "Foi a garotada que me chamou de volta."],
	["Foi a primeira pessoa do bairro a entrar na seleção. Hoje acompanha de perto quatro atletas da mesma rua.", "Quer levar o próximo treino aberto da seleção à cidade natal.", "Minha rua inteira vai parar por alguns minutos."],
	["A antiga escola deu seu nome a um torneio entre turmas. Todo ano, faz questão de entregar as medalhas.", "Quer voltar à escola e receber uma medalha das mãos dos alunos.", "A turma me fez prometer que eu ia tentar até o fim."],
	["Aprendeu a descansar entre competições depois de uma temporada em três continentes. Agora escolhe menos viagens.", "Quer chegar ao fim do ano com disposição para mais um ciclo.", "Viajei menos pra poder chegar melhor aqui."],
	["Dá aulas a treinadores iniciantes. Abre cada encontro mostrando um erro da própria carreira.", "Quer sair dos Jogos com material para uma aula sobre decisões difíceis.", "Os treinadores já estão preparando as perguntas."],
	["Ainda usa a mochila que ganhou na primeira convocação. A filha bordou uma estrela sobre o rasgo do bolso.", "Quer guardar a medalha no bolso que a filha consertou.", "A estrela da mochila é meu amuleto."],
	["No último ano, reduziu as viagens para treinar em casa com o irmão mais novo. Ele passou a organizar os horários.", "Quer levar o irmão à primeira competição internacional dele.", "Meu irmão montou a planilha. Hoje é o dia de conferir."],
]

# Pequenos hábitos fora da competição, de acordo com o jeito do atleta.
const HABITS := {
	"calmo": ["Cuida da horta comunitária.", "Desenha as ruas por onde passa.", "Faz pão nos dias de folga.", "Gosta de pescar ao amanhecer."],
	"explosivo": ["Toca bateria nas folgas.", "Disputa até o último ponto no dominó.", "Adora dançar depois do treino.", "Transforma o aquecimento em desafio."],
	"showman": ["Apresenta as festas do clube.", "Coleciona bandeiras das viagens.", "Ensina a torcida a puxar os cantos.", "Improvisa entrevistas com a equipe."],
	"timido": ["Manda cartões escritos à mão.", "Fotografa detalhes das arenas.", "Lê romances nas viagens.", "Leva um caderno de desenhos."],
	"focado": ["Monta quebra-cabeças nas viagens.", "Estuda xadrez nas folgas.", "Organiza fotos por temporada.", "Faz dobraduras entre os treinos."],
	"brincalhao": ["Inventa apelidos para a equipe.", "Imita a voz do locutor do clube.", "Coleciona meias estampadas.", "Leva um baralho em toda viagem."],
	"frio": ["Resolve palavras cruzadas de manhã.", "Conserta relógios antigos.", "Gosta de partidas longas de xadrez.", "Monta miniaturas de aviões."],
	"emotivo": ["Guarda bilhetes da torcida.", "Faz um álbum de cada temporada.", "Envia flores à equipe de apoio.", "Nunca perde os aniversários do clube."],
}

# Três decisões técnicas de cada prova, seguidas de uma fala sobre a primeira.
# A mesma pessoa mantém sua história quando muda de modalidade no editor.
const SKILLS := {
	"futsal": ["Amortece com a sola e gira para o lado de fora da marcação.", "Atrai a dobra e rola de calcanhar para a entrada do ala.", "Troca o pé de apoio na croqueta para abrir o chute cruzado.", "Quando o pivô segura, eu já estou no segundo pau."],
	"areia": ["Levanta a bola com os dedos do pé para fugir do quique irregular.", "Cava a areia com o apoio antes de emendar o voleio.", "Amortece na coxa e deixa a bola no alto para a devolução.", "Se eu deixar cair, cada montinho pode mudar a jogada."],
	"100m": ["Empurra os blocos com os dois pés e ergue o tronco aos poucos.", "Mantém as mãos soltas para poupar tensão nos últimos metros.", "Acelera com passadas curtas e só alonga quando ganha velocidade.", "O primeiro passo é pra frente. O alto vem depois."],
	"110mb": ["Ataca a barreira com o joelho alto e puxa a perna de trás bem rente.", "Busca o chão rápido para manter três passadas entre barreiras.", "Mantém o peito à frente para passar baixo sobre o obstáculo.", "Se eu subir demais, perco tempo lá em cima."],
	"4x100": ["Arranca ao ver o bastão cruzar a marca combinada e recebe sem olhar.", "Mantém a palma da mão firme até sentir o bastão.", "Chama a troca só quando já consegue alcançar a mão da frente.", "Quando eu vejo a marca, confio em quem vem atrás."],
	"200m": ["Sai da curva com o ombro de dentro baixo e o tronco já solto.", "Guarda um pouco de força no miolo da curva para abrir a passada na reta.", "Prefere as raias de fora, em que a curva aperta menos.", "Quem briga com a curva chega cansado na reta."],
	"400m": ["Deixa a velocidade correr sozinha na reta oposta.", "Segura o quadril alto quando as pernas começam a pesar.", "Usa os braços para manter a frequência nos últimos 60 metros.", "A prova começa quando a perna para de responder."],
	"400mb": ["Conta as passadas entre as barreiras e troca de perna antes de precisar.", "Ataca a sétima barreira como se fosse a primeira.", "Passa rente na curva para não ser jogado para fora.", "Se eu perder a conta, a barreira cobra."],
	"4x400": ["Olha para trás na passagem e só acelera quando o bastão está seguro.", "Escolhe a hora de entrar na raia de dentro sem perder embalo.", "Espera a reta final para passar por fora.", "Ninguém corre sozinho com um bastão na mão."],
	"1500m": ["Corre perto da ponta, com espaço para sair pela direita.", "Lê o ritmo da segunda volta antes de decidir quando atacar.", "Responde ao ataque aos poucos para não estourar.", "A última volta mostra quem mentiu nas três primeiras."],
	"fundo_pista": ["Encaixa a respiração nas passadas e não olha o relógio.", "Corre colado na corda para não dar metros de graça.", "Muda o ritmo no meio da prova para testar o grupo.", "Eu não corro 25 voltas. Corro uma, 25 vezes."],
	"3000obs": ["Pisa na barreira do fosso e cai longe da parte funda.", "Escolhe o lado livre antes de chegar ao obstáculo.", "Volta ao ritmo em três passadas depois da água.", "O fosso é igual para todos. O medo dele, não."],
	"marcha": ["Gira o quadril para alongar o passo sem perder o contato.", "Mantém os braços baixos quando a cadência sobe.", "Baixa o ritmo ao ver a placa amarela do juiz.", "O juiz não quer saber se você está com pressa."],
	"decatlo": ["Dosa o aquecimento entre as provas para chegar inteiro ao segundo dia.", "Aceita uma marca segura quando a queima custa caro.", "Faz as contas da tabela antes da última corrida.", "São dez chances de errar e dez de consertar."],
	"heptatlo": ["Abre bem nas barreiras para competir com calma no resto do dia.", "Troca de técnica depressa entre o peso e os 200 metros.", "Sabe quantos segundos pode ceder nos 800 metros.", "Eu não preciso ganhar uma prova. Preciso somar sete."],
	"livre_fundo": ["Mantém a pernada leve e deixa os braços levarem a prova.", "Nada na esteira do vizinho até a hora de abrir.", "Fecha os últimos 100 metros mais rápido que os primeiros.", "A piscina fica comprida para quem sai forte demais."],
	"rev_nado": ["Mira a mão de quem chega e solta os pés no toque.", "Entra na água limpo, sem perder o embalo da saída.", "Defende a posição nos primeiros 25 metros da perna.", "Quem está no bloco nada junto com quem está na água."],
	"geral": ["Troca de aparelho sem levar o erro do anterior.", "Sabe em qual aparelho arriscar e em qual segurar.", "Guarda perna e ombro para a última rotação.", "Eu só faço a conta quando descer do último aparelho."],
	"arco_r": ["Recebe o arco rolando pelos ombros sem encostar as mãos.", "Salta por dentro do arco sem quebrar o ritmo.", "Lança alto e chega embaixo antes de olhar.", "O arco me conta se eu inclinei demais."],
	"bola_r": ["Deixa a bola descansar na palma, sem apertar os dedos.", "Conduz a bola de uma mão à outra pelo peito.", "Usa o quique para marcar a música.", "Se eu agarrar a bola, ela para de dançar comigo."],
	"macas_r": ["Mantém os moinhos alternados durante o giro.", "Solta uma maça de cada vez, sempre na mesma altura.", "Pega as duas no fim do rolamento sem perder o compasso.", "Uma mão não pode saber o que a outra vai fazer."],
	"ritmica_geral": ["Muda de aparelho e de música com a mesma calma.", "Guarda o lançamento mais alto para quando precisa de nota.", "Poupa as pernas entre uma série e outra.", "São quatro histórias diferentes no mesmo dia."],
	"argolas": ["Sustenta a cruz com os cabos parados.", "Chega à parada pelo embalo, sem dobrar os braços.", "Guarda força para a saída na parte final da série.", "Dois segundos parado parecem um minuto."],
	"cavalo": ["Mantém o quadril alto e os pés longe do couro.", "Passa de uma alça à outra sem mudar o ritmo dos círculos.", "Apoia a mão cedo para o corpo não cair para o lado.", "Se o ritmo quebra, o cavalo ganha."],
	"paralelas_m": ["Balança dos ombros e chega estendido à parada de mãos.", "Solta as barras no alto do embalo e reencontra as duas juntas.", "Amortece a saída com os joelhos alinhados.", "A barra só devolve o que você deu a ela."],
	"guarnicao": ["Põe a pá na água junto com quem está à frente.", "Mantém a cadência da voga quando a prova aperta.", "Desliza no banco devagar para o barco não frear.", "Barco bom é o que parece ter uma pessoa só."],
	"canoa": ["Corrige o rumo no fim da remada, sem tirar a pá da água.", "Apoia o peso no joelho da frente para puxar mais longe.", "Mantém o quadril parado quando o vento bate de lado.", "De um lado só, qualquer erro vira curva."],
	"persegue": ["Reveza na ponta sem mudar a velocidade da fila.", "Sobe a curva ao sair da frente e desce colado na última roda.", "Mantém a cabeça baixa para o de trás gastar menos.", "Se a fila respira junta, a volta sai igual."],
	"vel_equipe": ["Empurra o bloco com o corpo todo na abertura.", "Deixa um palmo da roda da frente para ganhar embalo antes da linha.", "Abre para cima assim que cruza a linha de perseguição.", "Eu tenho uma volta. O resto é com quem vem atrás."],
	"omnium": ["Corre por fora na eliminação para nunca ficar encaixotado.", "Escolhe os sprints que vai disputar e descansa nos outros.", "Fecha o buraco do rival direto antes que ele abra meia volta.", "São quatro provas e uma conta só."],
	"crono": ["Guarda força nas descidas para gastar contra o vento.", "Só tira as mãos do extensor quando a curva obriga.", "Divide a rua em setores e decora a potência de cada um.", "O relógio não ataca. Quem ataca sou eu."],
	"vel_pista": ["Sobe a curva para guardar altura e desce no ataque.", "Fica quase parado na pista até o rival ter de sair na frente.", "Fecha a linha de baixo sem deixar a faixa vermelha.", "O segundo na pista escolhe quando a prova começa."],
	"distancia": ["Baixa o quadril no penúltimo passo e sobe rápido na tábua.", "Estende os calcanhares e lança o quadril à frente ao cair na areia.", "Repete o ritmo da corrida para acertar a tábua sem olhar para baixo.", "O salto começa no passo antes da tábua."],
	"triplo": ["Contém o primeiro salto para chegar com velocidade ao terceiro.", "Busca um apoio rápido entre a passada e a impulsão final.", "Usa os dois braços juntos para sair do último apoio.", "Preciso guardar perna pro terceiro salto."],
	"altura": ["Aperta a curva nas últimas passadas e sobe de costas para o sarrafo.", "Eleva o joelho livre para iniciar o giro na impulsão.", "Recolhe os calcanhares assim que o quadril passa pelo sarrafo.", "Se a curva encaixar, o giro vem sozinho."],
	"vara": ["Abaixa a vara aos poucos para encaixar a ponta sem frear a corrida.", "Estende os braços na entrada e leva os pés para cima no balanço.", "Espera a vara se estender antes de girar sobre o sarrafo.", "Quero ouvir o encaixe sem perder a passada."],
	"peso_arr": ["Inicia o arremesso com as pernas e deixa a mão para o final.", "Mantém o peso junto ao pescoço até o último instante.", "Finca o pé da frente para transferir a força do giro ao braço.", "O peso começa a andar lá embaixo, nos pés."],
	"disco": ["Conduz o giro com o quadril e mantém o braço longo.", "Acelera dentro do círculo sem encurtar a trajetória do disco.", "Solta o disco pela ponta do indicador para estabilizar o voo.", "Meu quadril chega antes. O braço vem buscar."],
	"martelo": ["Ganha velocidade a cada giro sem encolher os braços.", "Procura manter os dois pés em contato com o chão por mais tempo.", "Acompanha o ponto baixo do martelo para acertar a aceleração.", "Se eu puxar com os braços, perco o raio do giro."],
	"dardo": ["Trava a perna da frente para projetar o braço por cima do ombro.", "Leva o dardo para trás sem perder a velocidade nas passadas cruzadas.", "Orienta a ponta do dardo pelo vento antes da corrida.", "A perna da frente tem que aguentar a corrida toda."],
	"fossa": ["Olha para longe da casa e espera o prato aparecer.", "Atira cedo, antes que o prato abra o ângulo.", "Repete a mesma montagem da arma em cada posto.", "Eu chamo o prato só quando a cabeça está quieta."],
	"50livre": ["Sai da fase submersa direto para a primeira braçada.", "Reduz as respirações para manter a cabeça baixa até a chegada.", "Calcula a última braçada para tocar a borda em extensão.", "Quero levar a velocidade do mergulho pra superfície."],
	"100costas": ["Conta as braçadas a partir das bandeirolas para preparar a virada.", "Roda os ombros sem deixar a cabeça oscilar.", "Usa a ondulação depois da parede para recuperar velocidade.", "Das bandeirinhas até a parede, eu sei a conta."],
	"100peito": ["Aproxima os calcanhares sem abrir demais os joelhos na pernada.", "Projeta os braços no instante em que baixa a cabeça.", "Encurta o deslize quando aumenta a frequência no fim.", "Quero sentir a água na parte de dentro dos pés."],
	"100borboleta": ["Sincroniza a segunda pernada com a saída das mãos da água.", "Respira rente à superfície para evitar que o quadril afunde.", "Traz os braços relaxados por fora para poupar os ombros.", "Quando a mão sai, o pé já tem que estar batendo."],
	"200medley": ["Controla o ritmo no borboleta para chegar forte ao peito.", "Treina a transição de costas para peito até acertar a distância.", "Usa a última virada para acelerar a pernada do crawl.", "Se eu gastar tudo no borboleta, o peito cobra."],
	"remo": ["Empurra o finca-pés antes de abrir o tronco e puxar os punhos.", "Gira as pás rente à água para equilibrar o barco na recuperação.", "Alonga a remada quando o barco já ganhou velocidade.", "Primeiro as pernas. Se o braço puxar cedo, o barco sente."],
	"canoagem": ["Gira o tronco para levar a pá à frente sem esticar demais o ombro.", "Tira a pá na altura do quadril para manter a cadência.", "Pressiona o apoio do pé do lado da remada para dar potência.", "O caiaque anda quando o tronco entra na remada."],
	"800m": ["Busca a parte interna e deixa espaço para a arrancada.", "Acelera antes da última curva para evitar tráfego na reta.", "Deixa a liderança para a segunda volta e responde às mudanças de ritmo.", "Quero a raia de dentro e uma saída pro fim."],
	"maratona": ["Segura o ritmo no início para acelerar depois do quilômetro 30.", "Encurta a passada nas subidas e recupera o ritmo na descida.", "Antecipa a entrada nos postos para beber sem frear.", "A vontade de disparar no começo é o que me preocupa."],
	"aguas": ["Levanta só os olhos para conferir a posição da boia.", "Nada na esteira do grupo para guardar energia para a chegada.", "Abre espaço antes das boias para contornar sem perder a braçada.", "Quero ver a boia sem tirar o queixo da água."],
	"estrada": ["Busca abrigo no pelotão antes de atacar de longe.", "Observa o vento lateral para escolher o lado da roda da frente.", "Sobe em cadência alta para poupar as pernas para o sprint.", "Deixa o vento lá na frente um pouco."],
	"keirin": ["Espera a moto sair para buscar a roda que abre o sprint.", "Usa a parte alta da curva para ganhar velocidade na descida.", "Evita ficar junto à linha interna sem espaço para ultrapassar.", "Quando a moto sair, já preciso saber em qual roda ir."],
	"triatlo": ["Aumenta a pernada no fim da natação para entrar bem na transição.", "Reduz a marcha antes de descer da bicicleta para soltar as pernas.", "Começa a corrida com passos curtos até reencontrar o ritmo.", "Na última boia eu já penso na bicicleta."],
	"arco": ["Encosta a mão no mesmo ponto do maxilar antes de soltar a corda.", "Mantém o braço do arco alto até a flecha chegar ao alvo.", "Lê as bandeirolas e espera uma janela de vento constante.", "Se a mão encosta no lugar certo, eu sei."],
	"pistola": ["Pressiona o gatilho aos poucos enquanto alinha a massa de mira.", "Abaixa o braço e recomeça se a mira demora a estabilizar.", "Trava o punho e relaxa o ombro para conter a oscilação.", "Não preciso adivinhar a hora exata do disparo."],
	"carabina": ["Apoia o cotovelo no quadril para sustentar o peso da carabina.", "Usa a pausa natural depois de expirar para fazer o disparo.", "Repete o contato da bochecha com a coronha antes de mirar.", "Quanto menos força eu fizer pra sustentar, melhor."],
	"skeet": ["Mantém o cano em movimento depois de passar à frente do prato.", "Escolhe um ponto de espera diferente em cada posto.", "Prepara os pés para alcançar o segundo prato sem perder o equilíbrio.", "Se o cano parar no prato, eu cheguei tarde."],
	"golfe": ["Lê a inclinação do green a partir do lado mais baixo.", "Prefere deixar a bola abaixo da bandeira para subir no putt.", "Encurta o movimento contra o vento para manter o voo baixo.", "Gosto de ver a subida pelo lado de baixo."],
	"peso": ["Mantém a barra perto da canela e acelera ao passar dos joelhos.", "Entra rápido sob a barra e estabiliza os ombros antes de subir.", "Usa uma flexão curta de joelhos para impulsionar o arremesso.", "Preciso sentir a barra passar rente à perna."],
	"plataforma": ["Usa a borda da plataforma como referência para abrir o último giro.", "Trava os cotovelos e junta as mãos para entrar com pouca espuma.", "Fecha o corpo cedo para completar os giros com altura de sobra.", "Ver a plataforma de novo é meu sinal pra abrir."],
	"trampolim3": ["Acompanha a descida da prancha e espera o impulso de volta.", "Mantém o salto de chamada no centro da prancha.", "Estica o corpo antes da entrada para reduzir o respingo.", "Eu espero a prancha me devolver o impulso."],
	"sincro10": ["Combina a respiração com a da dupla para sair no mesmo instante.", "Ajusta o ritmo do giro ao tempo de abertura da dupla.", "Confere a distância da borda com a dupla antes da chamada.", "A gente ensaiou até a hora de puxar o ar."],
	"cama": ["Encontra a cruz central com o olhar entre um giro e outro.", "Controla a inclinação dos ombros para saltar no mesmo lugar.", "Abre o corpo cedo para preparar o salto seguinte.", "Quero cair dez vezes em cima da mesma cruz."],
	"mesa": ["Bloqueia os ombros ao tocar a mesa para ganhar altura no segundo voo.", "Confere a marca de saída para chegar ao trampolim em velocidade.", "Abre a rotação com tempo para enxergar o colchão.", "O contato na mesa é curto. Tem que render altura."],
	"solo": ["Amortece as aterrissagens com os joelhos sem dar o passo extra.", "Usa a diagonal inteira para ganhar velocidade na sequência acrobática.", "Guarda a série mais segura para a última diagonal.", "Quero ouvir o chão uma vez só na chegada."],
	"trave": ["Fixa o olhar na ponta da trave para recuperar o eixo depois dos giros.", "Liga os saltos sem interromper o ritmo da série.", "Mantém o quadril alinhado na saída para cair com os pés juntos.", "Olho lá na ponta. O pé sabe onde a trave está."],
	"paralelas": ["Estende o corpo na passagem pela barra baixa para ganhar balanço.", "Encontra a barra alta com os olhos antes de concluir a troca.", "Ajusta a abertura dos ombros para terminar o giro na vertical.", "Quando eu vejo a barra de cima, já sei se dá."],
	"barra": ["Acelera na parte baixa do giro para ganhar altura na soltura.", "Reabre os ombros para retomar a barra depois do voo.", "Espera a subida do corpo antes de iniciar a saída.", "Se o giro lá embaixo for bom, sobra tempo no ar."],
	"fita": ["Desenha espirais com o punho sem deixar a ponta da fita parar.", "Acompanha a vareta com os olhos durante o giro sob o lançamento.", "Varia a altura das serpentinas para acompanhar a música.", "Mesmo quando eu paro, a ponta da fita continua."],
	"nado_art": ["Conta os tempos debaixo da água para subir junto com a equipe.", "Ajusta a remada das mãos para sustentar as pernas na vertical.", "Usa a visão lateral para manter a formação nas trocas.", "Na hora em que a música some, a gente conta junto."],
	"boxe": ["Usa o jab para medir a distância antes de soltar o direto.", "Sai para o lado depois de cada combinação para evitar a resposta.", "Alterna golpes no corpo e na cabeça para abrir a guarda.", "O jab me diz até onde eu posso entrar."],
	"tkd": ["Disfarça a altura do chute até o último instante.", "Usa a perna da frente para impedir a aproximação.", "Recua meio passo antes de responder com um chute giratório.", "Quero que o chute pareça baixo até o fim."],
	"florete": ["Avança com a ponta baixa e só estende o braço quando o rival recua.", "Bate na lâmina antes de atacar, para ficar com a prioridade.", "Defende com pouca mão e responde no ombro.", "Quem tem a vez decide. Eu só ataco quando a vez é minha."],
	"sabre": ["Decide a saída nos primeiros dois passos.", "Deixa o ataque passar e retoma com um corte na cabeça.", "Muda o ritmo do avanço para o rival parar cedo demais.", "No sabre, pensar depois do allez já é tarde."],
	"greco": ["Ganha a pegada por dentro antes de levantar o rival.", "Usa o quadril para a projeção e cai já controlando.", "Pressiona até o rival recuar para a borda.", "Sem as pernas, tudo começa no abraço."],
	"carabina50": ["Troca de posição sem apressar a respiração.", "Guarda tempo para a posição em pé, a mais difícil.", "Lê as bandeiras de vento antes de cada tiro.", "Deitado eu descanso. Em pé é que se ganha."],
	"pistola25": ["Sobe o braço sempre na mesma velocidade.", "Acerta o ritmo dos cinco tiros pelo primeiro.", "Aperta o gatilho em um só movimento, sem corrigir a mira.", "O quinto tiro começa no primeiro."],
	"duplas": ["Combina com a dupla quem cobre o meio antes de cada ponto.", "Avisa cedo quando sai da posição para buscar a bola.", "Troca de lado com a dupla sem deixar espaço aberto.", "Metade do meu jogo é saber onde a minha dupla está."],
	"espada": ["Ameaça o punho para abrir caminho até o tronco.", "Provoca o avanço e recua para acertar o antebraço.", "Muda o tamanho dos passos antes do afundo para esconder a distância.", "Às vezes o alvo mais perto é a mão."],
	"judo": ["Provoca um passo à frente antes de entrar com o quadril.", "Muda a pegada na manga para impedir o contra-ataque.", "Liga a tentativa de queda à imobilização sem largar a gola.", "Preciso sentir o peso mudar de pé."],
	"luta": ["Baixa o nível do quadril antes de atacar as duas pernas.", "Controla o punho para abrir caminho até as costas.", "Usa a pressão do ombro para conduzir a disputa até a borda.", "A entrada começa lá embaixo, no joelho."],
	"tenis": ["Saca aberto para atacar o espaço livre com a segunda bola.", "Insiste na diagonal até receber uma bola curta para mudar a direção.", "Varia a altura da bola para tirar o ritmo da troca.", "Eu já escolhi a segunda bola antes de sacar."],
	"tenis_mesa": ["Esconde a variação de efeito com a mesma preparação de saque.", "Recebe curto para impedir o ataque na terceira bola.", "Mira a troca entre direita e esquerda para travar a resposta.", "Parece o mesmo saque. O quique entrega a diferença."],
	"badminton": ["Mostra o movimento de cortada e deixa a peteca cair junto à rede.", "Joga no fundo para abrir espaço na frente da quadra.", "Volta ao centro em passos curtos para reagir ao golpe seguinte.", "Se a defesa recuar, vou deixar a peteca bem curta."],
	"squash": ["Recupera o centro da quadra depois de cada golpe no fundo.", "Prende a bola junto à parede lateral até conseguir uma devolução curta.", "Voleia cedo para tirar tempo de quem ainda volta do canto.", "Meu primeiro passo depois da batida é de volta ao T."],
	"volei": ["Explora a mão de fora do bloqueio para desviar a bola para longe.", "Varia a profundidade do saque para separar a linha de passe.", "Observa o ombro de quem ataca antes de montar a defesa.", "Se a mão de fora aparecer, eu vou nela."],
	"praia": ["Espera o bloqueio subir para largar a bola no fundo.", "Combina os sinais com a dupla antes de escolher onde sacar.", "Usa o vento para encurtar o saque e tirar a recepção do lugar.", "Se o bloqueio subir cedo, sobra areia lá atrás."],
	"fut": ["Olha por cima do ombro antes de receber para já girar com a bola.", "Atrai a marcação para um lado e inverte o jogo de primeira.", "Pressiona assim que perde a bola para impedir o contra-ataque.", "Gosto de saber quem vem antes do primeiro toque."],
	"hand": ["Salta como se fosse arremessar e procura o pivô no último instante.", "Muda o braço de altura para passar pela linha do bloqueio.", "Acelera a saída assim que a defesa recupera a bola.", "Se dois subirem comigo, o pivô vai ficar livre."],
	"hoq": ["Conduz rente à linha de fundo e busca o passe para trás na área.", "Amortece a bola com o taco já voltado para a jogada seguinte.", "Usa passes rasteiros de primeira para atravessar a pressão.", "Da linha de fundo eu vejo a defesa inteira virar."],
	"polo": ["Mantém o tronco alto com a pernada para enxergar o passe no centro.", "Finge o arremesso antes de mudar o lado do ataque.", "Nada de cabeça erguida para localizar a bola no contra-ataque.", "Se eu subir um pouco mais, enxergo o passe."],
	"lax": ["Troca o taco de lado para proteger a bola ao contornar o gol.", "Corta por dentro assim que a marcação acompanha o passe.", "Arremessa em movimento antes de a defesa fechar o ângulo.", "Atrás do gol dá pra ver quem perdeu a marcação."],
	"basq": ["Espera a ajuda da defesa para passar a quem ficou livre no canto.", "Usa a mudança de ritmo para abrir caminho até a cesta.", "Bloqueia o caminho para o aro antes de disputar o rebote.", "Se a ajuda chegar, o passe já vai pro canto."],
	"b3": ["Sai rápido com a bola para além do arco depois do rebote defensivo.", "Usa o corta-luz cedo para aproveitar a posse curta.", "Ameaça a bola de dois e ataca a cesta quando a defesa avança.", "Pegou o rebote, já procura quem saiu do arco."],
	"rug": ["Fixa a marcação antes de passar para quem vem pela ponta.", "Muda a linha de corrida para atacar o intervalo entre dois defensores.", "Acompanha o avanço por dentro para receber depois do contato.", "Quero que a marcação venha comigo e solte a ponta."],
	"flag": ["Disfarça a mudança de rota com os ombros até o último passo.", "Ataca o espaço entre as marcações para receber em movimento.", "Observa o quadril de quem corre antes de buscar a fita.", "Minha rota só muda quando a defesa vira o quadril."],
	"surfe": ["Procura a parte mais funda da base para subir com velocidade.", "Lê a formação da parede antes de escolher a primeira manobra.", "Volta para perto da espuma quando a onda começa a perder força.", "Se a base encaixar, dá pra subir até a borda."],
	"skate_rua": ["Ajusta os pés antes da borda para sair da manobra em linha reta.", "Mantém a velocidade entre o corrimão e a escada.", "Gira os ombros primeiro para travar o skate no corrimão.", "Quero ouvir as quatro rodas voltarem juntas."],
	"skate_park": ["Dobra os joelhos na transição para ganhar altura na parede seguinte.", "Escolhe a diagonal mais longa para chegar ao aéreo com velocidade.", "Busca a parte mais funda da pista antes da sequência de giros.", "É lá embaixo que eu ganho altura."],
	"bmx_free": ["Olha para a aterrissagem antes de terminar a rotação da bicicleta.", "Liga as rampas sem pedalar para manter a linha fluida.", "Estende os braços no alto e recolhe a bicicleta antes da descida.", "Quero ver a rampa antes de a bike terminar o giro."],
	"bmx_race": ["Impulsiona a bicicleta nas descidas para ganhar velocidade sem saltar.", "Busca a parte interna logo depois de sair do portão.", "Inclina a bicicleta na curva para acelerar antes da reta.", "Quero as rodas no chão onde dá pra ganhar impulso."],
	"mtb": ["Freia antes das pedras e solta a bicicleta na descida.", "Alivia o peso na roda da frente para cruzar as raízes.", "Troca a marcha antes da subida para preservar a tração.", "Se eu frear em cima da pedra, já cheguei tarde."],
	"esc_vel": ["Repete a sequência de pés até dispensar o olhar nos primeiros apoios.", "Impulsiona o quadril para cima antes de trocar a mão.", "Alonga o último movimento para bater no sensor sem parar.", "Se eu precisar procurar o primeiro pé, perdi tempo."],
	"esc_guia": ["Descansa com o braço estendido antes de costurar a corda.", "Encosta o quadril na parede para poupar os antebraços.", "Identifica os pontos de descanso ainda na leitura da via.", "Eu conto os descansos antes de contar as agarras."],
	"esc_boul": ["Testa a posição do quadril antes de mudar a sequência de mãos.", "Usa o calcanhar para sustentar o corpo no teto.", "Controla o balanço antes de firmar as duas mãos no topo.", "Às vezes a resposta é virar o quadril dois dedos."],
	"vela_bote": ["Procura as manchas escuras na água para antecipar as rajadas.", "Usa o peso do corpo para manter o barco plano na subida contra o vento.", "Prepara a mudança de bordo antes de chegar à boia.", "Tem vento novo chegando naquela faixa escura."],
	"vela_skiff": ["Sai para o trapézio antes de a rajada bater no pano.", "Conta em voz alta para a dupla virar junta.", "Arria o balão no último instante antes do portão.", "Passa por baixo da retranca sem perder a escota."],
	"vela_wind": ["Ajusta a inclinação da vela antes de a rajada alcançar a prancha.", "Transfere o peso para o pé da frente ao sair da curva.", "Mantém o olhar na próxima boia durante a troca de lado da vela.", "Se eu esperar a rajada bater, ela me leva junto."],
	"ski": ["Faz a troca de pressão dos pés antes da próxima baliza.", "Encosta a caneleira no bastão interno para encurtar a curva.", "Lê a sequência de portas verticais e evita uma virada desnecessária.", "Eu conto duas portas à frente. Se olho só a primeira, já perdi a segunda."],
	"ski_gigante": ["Começa o arco da curva acima da bandeira para ganhar velocidade na saída.", "Passa o peso ao esqui de fora antes de cruzar a linha da porta.", "Liga duas curvas longas sem deixar a cauda dos esquis derrapar.", "Eu olho a saída da curva. A bandeira já ficou pra trás."],
	"ski_super_g": ["Memoriza as mudanças de inclinação na inspeção da pista.", "Sustenta um arco longo e fecha a posição nas retas.", "Adianta a troca de borda antes de uma porta escondida pela lombada.", "Tenho uma descida só. Na inspeção eu já escolho onde vou abrir a curva."],
	"ski_descida": ["Abaixa o tronco e aproxima os punhos para cortar o vento nas retas.", "Absorve as ondulações com os joelhos para manter os esquis na neve.", "Abre a postura antes das curvas de alta velocidade para controlar a entrada.", "Onde a pista fica plana, qualquer correção custa velocidade."],
	"snow": ["Conserva a velocidade ao trocar a borda do calcanhar pela da ponta dos pés.", "Usa a flexão dos joelhos para passar sobre as ondulações da neve.", "Toma a linha por dentro da bandeira sem derrapar no final da curva.", "Mesmo com a outra prancha ao lado, minha referência é a próxima bandeira."],
	"slalom_k1": ["Entra de lado na corrente para sair da porta já em aceleração.", "Usa a remada de apoio para girar junto à baliza.", "Traça a saída da porta de subida antes de entrar no remanso.", "Antes de entrar na porta eu já quero ver a saída."],
	"slalom_x": ["Busca água livre logo depois da rampa de largada.", "Inicia o giro na zona obrigatória com a pá já pronta para a saída.", "Escolhe a porta de subida com menos barcos na aproximação.", "Na primeira onda eu quero um espaço só meu."],
	"beisebol": ["Acompanha a bola até tarde para reconhecer a mudança de velocidade.", "Encurta a rebatida quando a contagem chega a dois strikes.", "Observa o primeiro movimento de quem lança antes de avançar de base.", "Quero ver bem a bola antes de decidir se vou nela."],
	"softbol": ["Prepara o taco cedo para reagir ao lançamento por baixo.", "Amortece a bola com o taco para fazer avançar quem está na base.", "Olha o giro da bola para antecipar a mudança de altura.", "A distância é curta. O taco já precisa estar pronto."],
	"cricket": ["Procura espaços na defesa para trocar de ponta sem arriscar a eliminação.", "Avança o pé da frente para atacar os lançamentos mais cheios.", "Usa a velocidade da bola para desviá-la por trás da linha de defesa.", "Uma corrida aqui e a gente já troca de ponta."],
	"hip_saltos": ["Conta as passadas entre obstáculos para ajustar a aproximação.", "Solta as mãos sobre o salto para deixar o cavalo estender o pescoço.", "Abre a curva para chegar de frente ao segundo obstáculo.", "A distância entre os saltos a gente acerta na curva."],
	"hip_adestramento": ["Prepara a mudança de andamento com um ajuste discreto no assento.", "Usa a respiração para manter o ritmo nas transições.", "Busca o alinhamento do cavalo antes de entrar na linha central.", "Quanto menos aparecer o meu pedido, melhor."],
	"hip_cce": ["Equilibra o galope antes de entrar nos obstáculos de água.", "Deixa o cavalo alongar a passada nos trechos planos do percurso.", "Conserva o ritmo na aproximação dos obstáculos em descida.", "Antes da água, eu preciso sentir o galope na mão."],
	"pent": ["Encurta a passada antes do estande para estabilizar a respiração.", "Estuda o alcance do adversário logo no primeiro avanço da esgrima.", "Alterna as mãos nos obstáculos para preservar a força da pegada.", "Meu tiro começa nos últimos passos da corrida."],
}

# Sem evento, o editor mostra a especialidade de origem do personagem.
const SPECIALTY := {
	"esqui": "ski", "snowboard": "snow",
	"atletismo": "100m", "natacao": "50livre", "tiro": "pistola", "saltos": "plataforma",
	"trampolim": "cama", "ginastica": "mesa", "ritmica": "fita", "artistico": "nado_art",
	"taekwondo": "tkd", "esgrima": "espada", "volei_praia": "praia", "futebol": "fut",
	"handebol": "hand", "hoquei": "hoq", "lacrosse": "lax", "basquete": "basq",
	"rugby": "rug", "skate": "skate_rua", "bmx": "bmx_free", "ciclismo": "estrada",
	"escalada": "esc_vel", "vela": "vela_bote", "hipismo": "hip_saltos", "pentatlo": "pent",
}

# Chegada, vitória e revanche. As duas opções de cada momento preservam
# o tom do personagem mesmo nas modalidades em que ele compete em equipe.
const REPLIES := {
	"calmo": ["Eu me dou um minuto antes da chamada.", "Já passou a pressa. Agora dá pra começar.",
		"Vou sentar e ouvir esse barulho um pouco.", "Deixa eu guardar esse instante.",
		"Vamos rever com calma e voltar.", "Respira. Agora eu quero tentar de novo."],
	"explosivo": ["Ainda bem que já vão chamar!", "Olha a minha mão. Não para quieta!",
		"Agora sim eu posso gritar!", "Alguém me segura que eu vou dar outra volta!",
		"Quero outra chance enquanto o corpo tá quente!", "Essa escapou. Vamos de novo!"],
	"showman": ["Será que dá pra ouvir a torcida lá de casa?", "Hoje eu quero ver essa arquibancada de pé.",
		"Quem veio de longe, faz barulho!", "A foto tem que pegar todo mundo lá atrás!",
		"Fica aí que eu quero mais uma chance.", "Ainda dá tempo de levantar essa torcida."],
	"timido": ["Já achei um rosto conhecido na torcida.", "Posso responder depois da prova?",
		"Minha voz sumiu. Dá pra ouvir daí?", "Vou ligar pra casa antes das entrevistas.",
		"Vou dar uma volta antes de ver o replay.", "Quero tentar outra vez, se der."],
	"focado": ["Tem um detalhe que eu quero acertar hoje.", "Repassei a sequência no ônibus.",
		"Preciso guardar o vídeo desse final.", "Quero repetir esse treino na volta.",
		"Vou voltar o vídeo uns segundos.", "Vou ajustar o começo."],
	"brincalhao": ["Fiz cara séria. Durou uns cinco segundos.", "Se eu falar com o espelho, é reunião de equipe.",
		"Quem foi que disse que eu devia ficar em casa?", "Tem como mandar uma cópia dessa foto pra turma?",
		"Eu aceito uma segunda chance e um copo d’água.", "Quem foi que combinou que valia só uma?"],
	"frio": ["Já sei onde quero arriscar.", "Só preciso ouvir a chamada.",
		"Deu o que a gente treinou.", "Temos o resultado. Agora eu olho os detalhes.",
		"Vi a brecha. Vou voltar por ali.", "Mudo um detalhe e tento outra vez."],
	"emotivo": ["Quantas vezes eu sonhei com esse lugar!", "Acabei de ouvir meu nome lá de cima.",
		"Eu quero abraçar tanta gente agora!", "Ainda não consigo dizer em voz alta.",
		"Hoje doeu. Amanhã a gente conversa.", "Preciso de um abraço antes da próxima."],
}


static func discipline(p: Dictionary, ev: Dictionary) -> String:
	var id := str(ev.get("id", ""))
	match id:
		"mesa_m", "mesa_f": return "tenis_mesa"
		"salto_m": return "mesa"
		"100mb_f": return "110mb"
		"":
			var sport := str(p.get("modalidade", "atletismo"))
			return str(SPECIALTY.get(sport, sport))
	if id in ["paralelas_m", "4x400_m"]:
		return id if SKILLS.has(id) else "4x400"
	var base := id.trim_suffix("_m").trim_suffix("_f")
	if SKILLS.has(base):
		return base
	if SKILLS.has(id):
		return id
	match base:
		"4x100_x": return "4x100"
		"4x400_x": return "4x400"
		"5000m", "10000m": return "fundo_pista"
		"400livre", "800livre", "1500livre": return "livre_fundo"
		"100livre", "200livre": return "50livre"
		"400medley": return "200medley"
		"k4", "remo2x", "remo8": return "guarnicao"
		"c1", "slalom_c1": return "canoa"
	if str(ev.get("script", "")) == "swim":
		if id.begins_with("4x"):
			return "rev_nado"
		for nado: String in ["costas", "peito", "borboleta"]:
			if base.ends_with(nado):
				return "100" + nado
	if str(ev.get("script", "")) == "lifting":
		return "peso"
	# duplas e equipes mistas têm técnica própria; as categorias de peso herdam a do esporte
	var raiz := id.get_slice("_", 0)
	if id.ends_with("_dm") or id.ends_with("_df") or (id.ends_with("_mx") and raiz in ["tenis", "mesa", "badminton"]):
		return "duplas"
	return raiz


static func identity(p: Dictionary) -> int:
	return int(p.get("visual", p.get("semente", 1)))


## Um índice por aspecto do perfil. Incluir uma técnica não muda a biografia.
static func _index(seed_id: int, key: String, count: int) -> int:
	return hash("%d/%s" % [seed_id, key]) % count


static func story(p: Dictionary, ev: Dictionary, base: Array) -> Dictionary:
	var seed_id := identity(p)
	var age := int(p.get("spec", {}).get("idade", 25))
	var manner := str(p.get("traco", "calmo"))
	var pool: Array = START if age <= 22 else (PRIME if age <= 29 else LATER)
	var past: Array = pool[_index(seed_id, "vida", pool.size())]
	var habits: Array = HABITS.get(manner, HABITS["calmo"])
	var key := discipline(p, ev)
	var skill: Array = SKILLS.get(key, ["Estuda os vídeos da equipe para decidir quando acelerar.",
		"Repete a parte mais difícil no fim do treino.", "Conserva energia para a parte decisiva.", "Tenho um detalhe novo pra testar."])
	var pick := _index(seed_id, key, 3)
	if p.get("funcao","") == "goleiro":
		skill = [
			"Fecha o primeiro poste e se adianta para reduzir o ângulo da finalização.",
			"Acompanha a troca de passes em passos curtos e firma o apoio antes da defesa.",
			"Orienta a cobertura e procura o lado livre para iniciar o contra-ataque.",
			"Vou avisar quem estiver livre nas costas da defesa."
		]
	var arrival := str(past[2])
	if pick == 0 and _index(seed_id, "lembrete", 2) == 0:
		arrival = str(skill[3])
	elif _index(seed_id, "voz", 3) == 0:
		arrival = reply(p, 0, base)
	return {"bio": past[0], "motivacao": past[1], "tecnica": skill[pick], "fala": arrival,
		"curiosidade": habits[_index(seed_id, "hábito", habits.size())]}


static func reply(p: Dictionary, moment: int, base: Array) -> String:
	var options: Array = REPLIES.get(str(p.get("traco", "calmo")), REPLIES["calmo"])
	var k := _index(identity(p), "fala%d" % moment, 3)
	return str(base[moment] if k == 2 else options[moment * 2 + k])
