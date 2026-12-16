# 19. A cidade acontecendo de verdade

Regra do dono: coisas acontecem de verdade na cidade, sem o jogador provocar. Elas nascem
de duas fontes que trabalham juntas.

## 19.1 Eventos que emergem da simulação (a maioria)

Não são scripts: surgem quando as condições dos moradores se encontram.

| Condições na simulação | O que acontece |
|---|---|
| morador endividado + oportunidade + traço malandro | furto de celular no ônibus, saidinha de banco |
| casal com ciúme alto + fofoca chegou | briga em casa que os vizinhos ouvem, polícia chamada |
| torcidas rivais + jogo + bebida | confronto na saída do estádio |
| motorista apressado + chuva + cruzamento | acidente, engarrafamento, ambulância |
| facção A com território fraco + facção B forte | invasão do morro, tiroteio, operação policial no dia seguinte |
| curto em fiação velha + calor | incêndio na casa, bombeiros, vizinhos ajudando |
| dono de loja falindo + seguro alto | incêndio "acidental" que a perícia investiga |
| idoso doente + sozinho | morte em casa, descoberta dias depois pelo vizinho |
| jovens + sábado + som | churrasco na laje que vira festa do bairro |
| dependente em abstinência + família | roubo dentro de casa, briga, internação |
| político + eleição + caixa dois | escândalo na TV, protesto, prisão |

## 19.2 Diretor da cidade (o ritmo)

Um **diretor** (`sim/city_director.gd`, a criar) observa a cidade e garante que haja vida
perto do jogador sem forçar o absurdo:
- Mede a **intensidade** do que o jogador viu na última meia hora e equilibra: depois de
  um tiroteio, a cidade acalma; depois de uma hora tranquila, aumenta a chance de algo
  acontecer *dentro das regras da simulação* (aproxima eventos que já iam ocorrer, não
  inventa motivo).
- Respeita bairro e hora: assalto é mais provável na saída do metrô à noite, briga no
  bar às 2h, acidente na hora do rush, culto no domingo de manhã.
- Mantém uma **taxa por bairro** calibrada pelo perfil do bairro (cap. 1.2), visível no
  painel de depuração.

## 19.3 Catálogo de acontecimentos (amostra; meta de ~10 mil tipos, seção 19.6)

**Crime e confusão**: assalto a pedestre, a ônibus, a loja, a banco; arrastão na praia;
sequestro-relâmpago; perseguição policial; tiroteio entre facções; operação policial com
helicóptero; briga de bar; briga de trânsito; briga de casal; linchamento de ladrão
(com a polícia chegando); flagrante de traição; vandalismo; racha de madrugada.

**Acidentes e emergências**: batida de carro, atropelamento, moto que derrapa, ônibus que
tomba, incêndio em casa e em loja, vazamento de gás, desabamento de laje, afogamento,
infarto na rua, parto no táxi, cachorro que morde, queda de árvore na chuva, apagão.

**Vida social**: casamento com cortejo e buzinaço, velório e enterro, batizado, aniversário
com bolo no salão, chá de bebê, formatura, despedida de solteiro, mudança com caminhão,
reunião de condomínio, briga de vizinho por barulho, festa de rua, roda de samba,
pagode no bar, baile, churrasco de domingo, culto de rua, procissão.

**Trabalho e cidade**: obra na rua, poda de árvore, troca de semáforo, greve de ônibus,
protesto com bloqueio, feira livre, entrega de gás, mudança de inquilino, inauguração de
loja (com balão e carro de som), fechamento de loja, leilão, blitz da Lei Seca,
fiscalização da prefeitura recolhendo camelô.

**Mídia e fama**: equipe de TV filmando reportagem, gravação de novela na praia,
celebridade vista no shopping, vídeo viral sendo filmado, carro de som de campanha.

**Natureza**: temporal, alagamento, ressaca, neblina, queimada, cheia, deslizamento
(cap. 12.4), revoada de pássaros, baleia vista da praia.

## 19.4 Como o jogador fica sabendo

Ver de perto, ouvir de longe (sirene, tiro, música), ver fumaça e helicóptero, receber
mensagem de um amigo ("tá tendo tiroteio no morro, não sobe"), ver no app Rolê, ouvir no
rádio do carro, ver no telejornal da noite, ler no jornal do dia seguinte. Cada canal
pode distorcer o fato (cap. 2.6).

## 19.5 O jogador pode entrar em qualquer acontecimento

Ajudar, filmar, roubar no meio da confusão, separar a briga, salvar o afogado, perseguir o
assaltante, ser testemunha (e depor, ou não), lucrar (vender água no protesto), ou só
seguir caminho. O resultado entra na memória de todos os envolvidos.

## 19.6 Como chegar a ~10 mil tipos de acontecimento, todos naturais

Meta do dono: **cerca de 10 mil tipos distintos de acontecimento**, todos nascidos da vida
da cidade, nenhum "sorteado do nada".

**Natural = tem causa na simulação.** Um acontecimento só ocorre quando as condições dele
existem de verdade: as pessoas, o motivo, o lugar, a hora e a oportunidade. O diretor
(19.2) só ajusta o ritmo, nunca cria causa.

**Como os tipos se multiplicam** (`data/events/*.json`, a criar)

| Peça | Quantidade | Exemplos |
|---|---|---|
| **Núcleos** (o que acontece) | ~400 | assalto, briga, acidente, pedido de casamento, incêndio, infarto, flagrante, festa, despejo, parto |
| **Motivos** (por que) | ~60 | dívida, ciúme, vingança, bebida, droga, fome, honra, paixão, inveja, acaso, pressa, doença |
| **Envolvidos** (relação entre quem participa) | ~40 | estranhos, vizinhos, casal, ex, pais e filhos, chefe e empregado, facções rivais, polícia e suspeito |
| **Lugares** (tipos de interior e exterior) | ~420 + ruas | bar, ônibus, praia, igreja, estádio, motel, escola, iate |
| **Desfechos** | ~25 | resolve-se, escala, foge, polícia chega, alguém intervém, ferido, morto, vira fofoca, vira notícia |

Nem toda combinação faz sentido. Cada núcleo declara os motivos, envolvidos e lugares
**compatíveis** e as regras que mudam o jeito de acontecer (briga de casal no motel é
diferente da briga de casal no almoço de domingo). Só as combinações coerentes entram na
conta: a meta é **~10 mil tipos coerentes**, cada um com animações, falas, reações e
consequências próprias, revisados por amostragem.

**Cadeias**: um acontecimento pode gerar outro (a briga no bar vira vingança três dias
depois; o acidente vira processo, velório, luto, mudança de casa). As cadeias multiplicam
as histórias muito além dos 10 mil tipos.

**Qualidade, não só número**
- Cada tipo tem pelo menos uma "assinatura" visível e sonora para o jogador reconhecer.
- O `sim_test --dias=30` mede variedade: quantos tipos distintos aconteceram, quanto se
  repetem, se algum aconteceu sem causa válida (falha o teste).
- Acontecimentos envolvendo menores seguem as regras do cap. 4.5 e 7.5: eles podem
  estar em eventos familiares e escolares; adolescentes também em brigas de turma (sem
  morte); nunca em conteúdo adulto.
