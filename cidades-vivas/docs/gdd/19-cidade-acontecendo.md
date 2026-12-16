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

## 19.3 Catálogo de acontecimentos (amostra de ~250 tipos)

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
