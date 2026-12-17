# 47. Mapa destrutível

Pedido do dono: o mapa todo destrutível. O cap. 4.7 já tem fogo que se alastra e lugares
que quebram. Este capítulo define **o que** quebra, **como** quebra, o que fica depois e como
a cidade se recupera. Também diz com franqueza onde está o limite e por quê.

## 47.1 Regra geral

- **Tudo que se vê pode ser danificado.** Não existe objeto "eterno" no mapa: poste,
  árvore, muro, carro, vitrine, telhado, asfalto e parede levam dano.
- **Cada coisa quebra do jeito do seu material.** Vidro estilhaça, madeira lasca e racha,
  tijolo esfarela, concreto trinca e expõe o ferro, metal amassa e rasga, telha quebra e
  cai.
- **O dano fica.** O buraco na parede, o vidro quebrado e a mancha de queimado continuam
  ali até alguém consertar (cap. 47.6). Ao sair e voltar, o jogador encontra tudo como
  deixou.
- **Destruir tem consequência.** Gente ferida, gente sem casa, polícia, Defesa Civil,
  seguro, conta, notícia e memória dos moradores.
- **Criança e adolescente nunca são feridos** por desabamento, explosão, fogo ou estilhaço.
  A física desvia o efeito e o `ActionGate` bloqueia o dano (cap. 4.5).

## 47.2 Escala do que cai

| Escala | Exemplos | Como quebra |
|---|---|---|
| **Objetos** | móveis, eletrodomésticos, garrafas, placas, lixeiras | quebra em pedaços com física; restos ficam no chão |
| **Peças da rua** | poste, semáforo, banca, ponto de ônibus, orelhão, hidrante, grade, árvore | entorta, cai, arranca da base; poste caído corta a luz do quarteirão, hidrante estoura e alaga a rua |
| **Paredes e pisos** | alvenaria, drywall, madeira, vidro, laje fina | furo, rachadura, buraco do tamanho do impacto, desabamento parcial; marreta abre passagem |
| **Construções pequenas** | barraco, quiosque, palafita, galpão de madeira, casa de autoconstrução de até 3 andares, ponte de madeira | **desabam de verdade** por fogo, explosão, batida de caminhão ou sobrecarga |
| **Construções médias** | casa de alvenaria, sobrado, prédio de até 5 andares, galpão, posto | colapso parcial ou total com peças pré-fraturadas (47.3); as vigas e a laje caem em pedaços grandes |
| **Prédios altos** | torres de 6 a 40 andares | perdem fachada, janelas, varandas e andares inteiros queimados ou explodidos; a estrutura principal fica de pé e o prédio é interditado |
| **Chão e vias** | asfalto, calçada, terra, gramado | cratera de explosão, marca de pneu, óleo, sangue, buraco aberto por obra ou por chuva |
| **Natureza** | árvores, mato, cerca viva, encosta | árvore cortada cai para o lado certo; mato queima; encosta encharcada desliza (cap. 12) |

**Por que torre alta não cai inteira**: um prédio de 30 andares caindo derrubaria dezenas de
interiores únicos com centenas de moradores e exigiria uma simulação de estrutura que nenhuma
máquina comum roda com a cidade inteira viva ao redor. Fica o dano pesado e visível, com
interdição e obra de anos. Desabamentos grandes aparecem em eventos raros e roteirizados
(cap. 30) com a mesma técnica de peças pré-fraturadas.

## 47.3 Como a destruição funciona

- **Pontos de vida por peça e material.** Cada peça tem resistência conforme o material
  (`surfaces.json`) e a espessura. Tiro, golpe, batida, fogo e explosão aplicam dano do seu
  tipo (perfuração, impacto, calor, onda de choque).
- **Fratura pré-calculada.** Paredes, lajes e móveis grandes saem do gerador já divididos
  em pedaços invisíveis. Quando quebram, os pedaços se soltam e viram física. É rápido e
  parece natural.
- **Fratura no momento.** Vidro e madeira fina rompem no ponto do impacto, com rachadura que
  se espalha a partir dali.
- **Integridade estrutural simples.** Cada construção sabe o que está apoiado no quê: laje
  sobre parede e pilar, telhado sobre viga, andar de cima sobre o de baixo. Se o apoio cai,
  o que estava em cima cai também. Casa de favela construída sem pilar cai mais fácil.
- **Entulho que pesa.** Os pedaços grandes ficam como física por alguns segundos e
  depois "assentam" como entulho estático, que bloqueia passagem, prende gente e precisa
  ser removido.
- **Poeira e fumaça.** Desabamento levanta nuvem de poeira que cobre pessoas e carros e
  baixa a visibilidade. Fogo produz fumaça que sobe pelos andares (cap. 4.7).

## 47.4 Sistemas ligados ao dano

- **Luz**: poste derrubado, transformador atingido ou fio cortado apagam o quarteirão. Os
  moradores reclamam, a geladeira desliga e o ladrão aproveita o escuro. A companhia de luz
  manda uma equipe.
- **Água**: cano estourado alaga a rua ou o apartamento de baixo. Caixa d'água furada
  esvazia.
- **Gás**: botijão atingido vaza, e com faísca explode. Gás encanado rompido exige evacuação
  da quadra pelos bombeiros.
- **Trânsito**: rua bloqueada por entulho, poste ou carro queimado. O trânsito se desvia e
  os ônibus mudam de itinerário (cap. 46.5).
- **Veículos**: lataria amassa por região, vidro quebra, pneu fura, motor fuma e pega fogo,
  carro capota. Carro queimado vira carcaça que o guincho leva (cap. 17).
- **Água e fogo juntos**: bombeiros apagam com mangueira, a água estraga o que o fogo não
  queimou e o chão fica molhado.

## 47.5 Gente no meio da destruição

- **Feridos e presos**: quem estava dentro pode ficar preso no entulho, ferido ou morto,
  sempre adultos (cap. 4.5). Vizinhos tentam tirar com as mãos, e os bombeiros chegam com
  equipamento (cap. 4.6).
- **Desabrigados**: quem perdeu a casa vai para a casa de parente, para o abrigo
  municipal, para a igreja ou para a rua (cap. 49). A família inteira muda de vida.
- **Reação**: pânico, curiosos filmando, saque em loja destruída, gente ajudando,
  repórter ao vivo (cap. 38).
- **Culpa**: a polícia e a perícia investigam quem causou. A seguradora também quer saber,
  e o dono processa o responsável se descobrir quem foi (cap. 36).

## 47.6 A cidade se recupera

Nada se conserta sozinho por mágica. Quem conserta são moradores com profissão (cap. 25):

| Dano | Quem conserta | Quanto tempo (em jogo) |
|---|---|---|
| Vidro quebrado | vidraceiro | 1 a 3 dias; antes disso, papelão ou madeira na janela |
| Parede furada | pedreiro e pintor | 2 a 10 dias |
| Poste e fiação | companhia de luz | horas a 2 dias |
| Cano estourado | companhia de água | horas |
| Carro destruído | guincho, oficina ou ferro-velho | dias; o dono anda de ônibus enquanto isso |
| Casa queimada | dono com pedreiro, se tiver dinheiro ou seguro | semanas a meses; sem dinheiro fica em ruína |
| Barraco desabado | o próprio morador com vizinhos, num mutirão de fim de semana | dias a semanas |
| Prédio interditado | construtora e Defesa Civil | meses a anos, com tapume e andaime |
| Asfalto com cratera | prefeitura | dias a semanas, mais rápido em bairro rico |

A diferença de tempo entre bairro rico e pobre é proposital e vem da simulação: o
bairro rico reclama mais alto, tem seguro e tem vereador.

**Rastro permanente**: o conserto nem sempre fica igual ao original. O piso remendado, a
parede com pintura diferente, a placa de "em reforma" e o terreno vazio onde havia a casa
ficam por muito tempo. Os moradores lembram e contam (cap. 33.5).

## 47.7 Destruir com propósito

O dano também é ferramenta:
- **Entrar**: marreta na parede, pé de cabra na porta, carro na vitrine, maçarico no cofre
  (cap. 4.1).
- **Fugir**: derrubar um portão com o carro, abrir passagem pela parede do vizinho.
- **Atacar**: incendiar o negócio do rival, explodir o carro de alguém, derrubar o barraco
  da boca adversária (cap. 48).
- **Trabalhar**: demolição de obra, corte de árvore, desmanche de carro, ferro-velho
  (cap. 25).

## 47.8 Desempenho e salvamento

- **Delta por célula**: cada célula de streaming (cap. 7) guarda só o que mudou em relação
  ao original. Ao recarregar, aplica as diferenças.
- **Limite de física ativa**: até ~2.000 pedaços em física ao mesmo tempo perto do jogador.
  O excedente assenta como entulho estático.
- **Entulho resumido longe**: fora da camada Perto, o dano vira estado ("casa 14 desabada,
  entulho na calçada") sem pedaços.
- **Meta**: um desabamento de sobrado com fogo e fumaça sem cair abaixo de 50 quadros por
  segundo em máquina média.

## 47.9 Testes e dados

| Teste | Falha se |
|---|---|
| Nada eterno | algum objeto visível sem material ou sem resistência |
| Apoio | algo fica flutuando depois que o que o segurava caiu |
| Persistência | dano some ao sair e voltar à célula sem conserto registrado |
| Conserto | dano sem ninguém responsável por consertar depois de 30 dias de jogo |
| Proteção | qualquer dano a menor por qualquer fonte |

**Dados novos**: `data/destruction.json` (resistência e tipo de fratura por material e peça),
`data/repairs.json` (quem conserta, tempo, custo), `data/utilities.json` (rede de luz, água e
gás por quarteirão).
