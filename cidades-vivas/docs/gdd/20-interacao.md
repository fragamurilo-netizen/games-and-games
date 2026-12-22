# 20. Interação com pessoas e com o mundo

Regra do dono: interação realista e robusta com NPCs e com o mundo. Este capítulo junta o
modelo que todos os outros usam.

## 20.1 O modelo: objetos e pessoas "inteligentes"

Toda coisa e toda pessoa anuncia o que pode ser feito com ela (**ofertas**), e cada oferta
tem **condições** (quem pode, quando, com o quê na mão, com que relação) e **efeitos**
(necessidades, relações, memória, crime, dinheiro). O jogador e os NPCs usam o mesmo
sistema: o que o morador faz, o jogador pode fazer, e vice-versa.

- Ofertas vêm dos dados (`objects.json`, `activities.json`, `interactions.json` a criar).
- O `ActionGate` (cap. 7.5) filtra tudo antes de aparecer.
- A **roda de interação** (cap. 13.2) mostra só o que faz sentido agora, ordenado pelo
  que o personagem provavelmente quer; segurar a tecla mostra o resto.

## 20.2 Conversa

Não é árvore de diálogo fixa. É um sistema de **assunto × tom × objetivo**:

- **Assuntos**: o que os dois sabem e gostam (futebol, novela, trabalho, família, fofoca
  sobre alguém que ambos conhecem, um acontecimento recente da cidade, religião,
  política, dinheiro, sexo entre adultos com intimidade suficiente).
- **Tons**: amigável, engraçado, sério, sedutor, agressivo, ameaçador, respeitoso.
- **Objetivos**: conhecer, agradar, pedir, convencer, mentir, descobrir um segredo,
  seduzir, intimidar, pedir desculpa, terminar.

Cada fala é avaliada pelo NPC (personalidade, humor, relação, contexto) e volta como
reação visível (rosto, corpo, resposta falada) e como mudança nos números. Escolher o
assunto certo com a pessoa certa é a habilidade; a ficha mostra pistas do que ela gosta
à medida que o jogador conhece.

**Ações de conversa especiais**
- **Perguntar** sobre alguém ou algo: o NPC conta o que sabe (da memória dele, com
  distorção), mente se tiver motivo, ou se recusa.
- **Persuadir** e **mentir**: teste de habilidade contra a desconfiança e a inteligência
  do NPC; mentira descoberta derruba confiança e espalha.
- **Intimidar**: funciona com medroso, provoca o valente, vira crime se tiver ameaça.
- **Subornar**: valor proporcional à renda e à honestidade; policial honesto prende.
- **Pedir favor**: emprestar dinheiro, carona, abrigo, um álibi, um contato; depende de
  confiança e cria dívida.
- **Negociar**: preço em loja informal, salário, aluguel, resgate, acordo de paz.

### Retrato e caixa de fala

Quando um **personagem da história** fala (elenco de `data/personagens.json`, fichas 01 a 48
de Maré Alta), a fala abre a **caixa de fala** na parte de
baixo da tela, com o **retrato** à esquerda, o nome, o papel e a fala escrita aos poucos.
Interagir (E) completa a fala ou passa para a próxima; sem toque, a caixa segue sozinha no
tempo de leitura. Moradores comuns falam em áudio, cada
um com a sua voz, sem texto sobre a cabeça nem retrato (legenda opcional no pé da tela).

- **Estilo do retrato**: busto semi-realista pintado, vista 3/4, luz quente de fim de tarde,
  fundo da cidade do personagem desfocado (ver `docs/ESTILO.md`, "Retratos").
- **Expressões**: no mínimo `neutra`, `feliz`, `brava` e `triste` por personagem.
- **Arquivo**: `assets/retratos/<id_personagem>_<expressao>.png`, 512×512, PNG. O id é o de
  `data/personagens.json` (ex.: `rosangela_bastos_brava.png`).
- **Faltando arquivo**: sem a expressão pedida usa a `neutra`; sem nenhuma, desenha uma
  silhueta neutra na mesma moldura, para o jogo nunca travar por falta de arte.
- **Moldura**: painel escuro da interface, borda verde-água `#3cc8c0` no retrato e faixa coral
  `#ff6b4a` no topo da caixa.
- Código: `scripts/ui/dialogue_box.gd` (`hud.dialogue.show_line(id, fala, expressao)`); fotos
  de conferência com `tools/dialogue_shots.gd`.

## 20.3 Interações físicas com pessoas

Cumprimentos (mão, abraço, beijo no rosto, toque de punho), tapinha nas costas, pegar na
mão, abraçar, consolar, carregar no colo ou nas costas, ajudar a levantar, apoiar quem
está bêbado ou ferido, fazer massagem, cortar cabelo, maquiar, tatuar, fazer curativo e
primeiros socorros, levar ao hospital, empurrar, segurar pelo braço, puxar para fora do
carro, revistar (policial ou ladrão), algemar, amarrar, arrastar, esconder um corpo.

Cada uma pede **consentimento simulado** quando é íntima ou social (um estranho não aceita
abraço), e vira **agressão ou crime** quando é forçada.

## 20.4 Pedir e mandar

- **Contratar** qualquer morador para um serviço (motorista, segurança, faxina, pedreiro,
  cúmplice), com preço pela profissão e pela confiança.
- **Seguidores**: amigos, parceiros e contratados podem acompanhar o jogador e receber
  ordens simples (siga, espere aqui, vigie a porta, dirija até, entre em silêncio, ataque,
  recue). Eles obedecem conforme lealdade e coragem, e podem se recusar.
- **Dar e trocar itens**: presente (com valor emocional pelo gosto), pagamento, troca,
  entregar uma arma, devolver o que foi roubado.

## 20.5 Interação com o mundo

- **Pegar qualquer objeto solto** que caiba nas mãos (cap. 18), largar, arremessar,
  empilhar, colocar em cima de móvel, esconder dentro de recipiente.
- **Usar** cada objeto pelo que ele é (cap. 3.3): ligar luz e aparelho, abrir torneira,
  sentar, deitar, cozinhar, tomar banho, ver TV, mexer no computador, tocar instrumento.
- **Portas, janelas, portões e trancas** com estados (aberto, fechado, trancado, quebrado),
  chave física, campainha, interfone, olho mágico.
- **Iluminação**: interruptor em cada cômodo; apagar a luz muda a visibilidade para todos.
- **Arrastar e empurrar** móveis (bloquear porta, alcançar janela), carrinho de mercado,
  carro sem motor.
- **Escalar e pular**: muro, cerca, janela, telhado, laje vizinha, varanda (com animação
  e risco de queda).
- **Esconder-se**: debaixo da cama, dentro do armário, atrás da cortina, no porta-malas,
  no meio da multidão.
- **Ver e ouvir**: espiar pelo olho mágico, ouvir atrás da porta, olhar pela janela,
  binóculos, câmera do celular.
- **Mexer em sistemas da cidade**: quadro de luz (apagar o prédio), registro de água,
  câmeras de segurança (desligar, apagar gravação), alarme, semáforo com ferramenta.

## 20.6 Resposta do mundo

Toda interação deixa marca em **quem viu** (memória), **no lugar** (objeto mudado, sujo,
quebrado, fora do lugar; o dono percebe) e **nos sistemas** (crime, economia, relação). O
morador que volta para casa e encontra a gaveta revirada liga para a polícia; o que acha
a porta destrancada desconfia; o que vê a geladeira vazia sai para o mercado.

## 20.7 Interação ainda mais realista: corpo, tempo e transição

- **Nada acontece por teletransporte**: toda interação tem aproximação, alinhamento,
  ação e saída animadas (cap. 7.1). Abrir a geladeira é andar até ela, pegar na alça,
  abrir, inclinar-se, pegar o item, fechar com o quadril.
- **Tempo real das coisas**: café leva 4 minutos de jogo para passar; banho, 10;
  arrombar uma porta reforçada, vários chutes; trocar um pneu, 15 minutos com macaco,
  chave de roda e estepe. O jogador pode acelerar o tempo (cap. 13.4), não pular etapas.
- **Mãos ocupadas importam**: com sacolas não dá para abrir a porta sem largar uma; com
  a arma na mão não dá para atender o celular; com criança no colo não dá para correr.
- **Objetos respondem fisicamente**: porta empurrada com força bate na parede e volta;
  copo cheio derrama se você corre; prato cai e quebra; gaveta puxada demais sai do trilho.
- **Interações a dois sincronizadas**: entregar algo para outra pessoa é um gesto em que
  as duas mãos se encontram; abraço ajusta altura e lado; carregar alguém tem peso.
- **Contexto muda a animação**: sentar no sofá cansado é desabar; sentar na igreja é
  devagar; sentar no bar é se debruçar no balcão.
- **Erros e acaso**: tropeçar no tapete quando bêbado, derrubar a chave no bueiro,
  esquecer a carteira em casa, a porta bater com a chave dentro.
