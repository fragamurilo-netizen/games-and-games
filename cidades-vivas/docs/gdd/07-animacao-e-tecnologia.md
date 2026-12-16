# 7. Animação e tecnologia

## 7.1 Animações reais

Régua: movimento de gente de verdade, sem pé deslizando, sem mão atravessando objeto, sem
pose de robô. Câmera isométrica com zoom perto expõe tudo, então a animação é prioridade.

**Fontes de movimento (todas compatíveis com a regra de licença do `AGENTS.md`)**
1. **Captura própria**: gravar o dono e amigos com câmeras comuns e software livre de captura
   sem marcadores (vídeo → esqueleto), limpar no Blender e exportar. É a fonte principal:
   movimento brasileiro de verdade (ginga, dança, jeito de sentar no boteco).
2. **Bibliotecas CC0** (ex.: pacotes de animação da Quaternius) para a base de locomoção,
   sempre anotadas no `ESTILO.md`.
3. **Procedural** (já existe no `human_animator.gd`) para o que se adapta: respiração,
   olhar, peso, inclinação em ladeira, tremor, ajustes de IK.

**Camadas de animação** (sobrepostas em cada personagem)

| Camada | O que faz |
|---|---|
| Locomoção por **motion matching** | escolhe, a cada quadro, o trecho da base de captura que melhor continua o movimento; transições naturais de parado → andar → correr → virar → parar |
| **IK de pés** | pés presos ao chão em escada, ladeira, meio-fio, areia; quadril abaixa no degrau |
| **IK de mãos** | mão pega maçaneta, copo, volante, corrimão, arma, a mão de outra pessoa |
| Parte de cima | ação (beber, falar ao celular, mirar) sobre a locomoção, com máscara por osso |
| **Interação a dois** | abraço, beijo, briga, dança, carregar ferido, intimidade: as duas pessoas são alinhadas por pontos de contato, não por posição fixa |
| Rosto | 30 controles faciais por emoção, piscar, olhar para quem fala, boca sincronizada com a fala |
| Secundária | cabelo, roupa solta, barriga, busto, bolsa, com mola física simples |
| **Ragdoll ativo** | ao levar golpe, tiro, empurrão ou atropelamento, o corpo vira física com músculos que tentam se equilibrar; mistura com animação para levantar, cambalear, cair de verdade, se proteger com os braços |

**Esqueleto**: sobe dos 19 ossos atuais para **~65** (dedos, coluna em 4, pescoço em 2,
ombros, pés com dedos, ossos de rosto). Corpos gerados (altura, peso, idade) continuam
procedurais; a animação é reajustada ao corpo (retarget) para criança, gordo, alto e idoso
andarem diferente com a mesma base.

**Catálogo mínimo da versão 1.0**: ~2.400 clipes base mais variantes (catálogo no cap. 26). Locomoção em 12 estilos, 160 profissões
com 3 a 6 ações cada, 40 danças, combate completo, todas as interações com objeto, 80
interações sociais, entrada e saída de todos os veículos, nadar, escalar muro, pular janela.

## 7.2 Física

- Motor de física do Godot 4.7 (Jolt, embutido) para corpos rígidos, ragdolls e veículos.
- **Colisão de tudo** (cap. 1.6): objetos têm caixa de colisão gerada da malha procedural.
- **Veículos com colisão e dano real**: deformação por vértice nas 12 regiões do carro,
  peças que soltam (para-choque, retrovisor, porta, roda), transferência de energia para os
  ocupantes (cinto, airbag, ferimento conforme velocidade).
- Pessoas como cápsulas com empurrão físico entre si; ragdoll ativo em contato forte.

## 7.3 Simulação em camadas (para caber ~315 mil moradores)

| Camada | Quem | Frequência | O que roda |
|---|---|---|---|
| **Perto** | até ~250 pessoas a ~80 m da câmera | todo quadro | corpo, animação completa, percepção, física |
| **Bairro** | ~6.000 na célula e vizinhas | 4×/s | posição no `Nav`, necessidades, conversas, percepção simples |
| **Cidade** | todos da cidade atual (até ~144 mil) | por evento de agenda | agenda planejada, trajetos calculados por horário (não passo a passo), trabalho, economia, relações |
| **Mundo** | quem está nas outras cidades e no campo | 1×/h de jogo | vida resumida: estatística do dia, eventos grandes (casou, morreu, preso, mudou) |

Na camada **Cidade** ninguém é atualizado a cada quadro: cada morador tem um plano do dia
com horários (sai de casa às 6h40, chega ao trabalho às 7h25) e só é recalculado quando
algo muda o plano. Assim 144 mil pessoas custam pouco, e quem é promovido para "Bairro"
aparece exatamente onde o plano dizia que estaria.

Promoção e rebaixamento entre camadas são **sem salto**: quem entra no raio "Perto" já está
no meio do que fazia. A base (`NpcManager` a ~60 m) é a primeira versão desta tabela.

**Desempenho**: a simulação de moradores, a fofoca, o trânsito, o fogo e o pathfinding saem
do GDScript para **C++ via GDExtension** quando passarem do orçamento, mantendo os dados em
JSON. Meta: 60 qps no PC do dono (a máquina-alvo, ver "Tamanho e máquina-alvo" no README)
com a qualidade máxima, 30 qps no mínimo no pior ponto. Placa de vídeo média (RTX 3060) com
1080p fica como referência para as opções gráficas mais baixas, não como teto de qualidade.

## 7.4 Mundo em células (streaming)

- Território em células de 256 × 256 m com 3 níveis de detalhe: **completo** (perto),
  **simplificado** (malha juntada, sem interior), **horizonte** (silhuetas e luzes).
- Interiores só são montados quando uma passagem é aberta (cap. 1.7), o que também poupa
  memória.
- Carregamento em segundo plano por thread; nunca tela de carregamento no mundo.
- **Cache em disco sem teto de tamanho**: células, interiores gerados, luz assada e LODs
  podem ficar pré-gerados no disco (dezenas de GB são aceitáveis) para carregar mais rápido e
  com mais detalhe. O limite é a memória na hora de jogar, não o espaço em disco.
- Hoje a cidade trava ~20 s ao carregar: o streaming resolve, e montar prédios passa a ser
  por célula.

## 7.5 Regras de segurança no código: `ActionGate`

Um único ponto do código (`scripts/core/action_gate.gd`, a criar) decide se uma ação pode
acontecer entre um ator e um alvo. Toda ação de dano, combate, sedução, intimidade, nudez e
acesso a lugar adulto passa por ele. Regras fixas, sem opção de menu que desligue:

As idades se dividem em três faixas: **criança** (0 a 12), **adolescente** (13 a 17) e
**adulto** (18+). O catálogo de ações mora em `data/actions.json`; cada ação tem categorias
(`dano`, `letal`, `arma`, `briga`, `romance_jovem`, `seducao`, `sexual`, `nudez`,
`lugar_adulto`...) e o código só pergunta `ActionGate.allows(acao, ator, alvo)`.

- **Criança**: nenhum dano, nenhum ataque, nenhuma ação de romance, sexual, de nudez ou de
  sedução, nenhuma entrada em lugar adulto.
- **Adolescente**: briga corporal permitida (cap. 4.5), mas o dano é sempre não letal
  (`ActionGate.max_damage` deixa a vida em 1 e o adolescente cai nocauteado); armas, fogo,
  explosão e atropelamento não o atingem. Nada de sedução, sexo, nudez ou lugar adulto.
  Namoro inocente só com outro adolescente (cap. 42.0).
- **Adulto**: tudo o que o jogo prevê, com as regras de consentimento.
- Ação sexual exige dois (ou mais) adultos, conscientes e com consentimento do sistema.
- `romance_jovem` exige dois adolescentes NPCs com no máximo 2 anos de diferença. Adulto e
  jogador nunca participam.
- Nenhuma ação de violência sexual existe no catálogo, e o `check` falha se uma aparecer.
- Teste automático (`check`) tenta todas as ações do catálogo contra pessoas de todas as
  idades de 0 a 17 e falha o CI se uma ação proibida passar, se um adolescente morrer ou se
  uma criança perder vida.

## 7.6 Áudio

- Som posicional de tudo: passos por piso e calçado, motor por modelo, sirene com efeito
  Doppler, tiros com eco por ambiente (beco, salão, campo aberto), vozes com sotaque.
- Rádio no carro com estações inventadas (funk, sertanejo, pagode, rock, gospel, notícias
  que citam eventos da simulação), músicas de compositores com licença livre ou
  encomendadas.
- Ambiente por bairro (cap. 1.2) e por hora: grilo no campo, culto no domingo, baile ao longe.

## 7.7 NPCs extremamente realistas

**Aparência**
- **Pele** com shader de subsuperfície (luz atravessa orelha e nariz), poros, oleosidade,
  manchas, pelos finos, rubor quando sente vergonha, calor ou desejo, suor no esforço e no
  calor, arrepio no frio, palidez quando ferido, olheira de quem dormiu mal.
- **Olhos** com córnea refletiva, pupila que dilata no escuro e com droga, lágrima, olho
  vermelho de quem chorou ou fumou, movimento sacádico (pequenos saltos naturais do olhar).
- **Cabelo** em mechas com física leve, que molha, desarruma com vento e com sexo, fica
  oleoso sem banho; barba que cresce dia a dia.
- **Roupa** com dobras, manchas, suor nas axilas, molhada colando no corpo.
- **Corpo** com respiração visível (mais rápida correndo ou com medo), barriga e peito que
  se mexem, músculo que contrai no esforço.

**Comportamento**
- **Microexpressões** pela emoção (cap. 2.3): o sorriso falso não chega aos olhos, a raiva
  contida aperta a mandíbula, o mentiroso desvia o olhar.
- **Olhar social**: as pessoas olham quem fala, desviam de estranho encarando, encaram
  quem é bonito ou estranho, olham o celular quando ficam sem graça.
- **Gestos de conversa** pelo sotaque e personalidade: brasileiro fala com as mãos; o
  tímido cruza os braços; o extrovertido toca no braço do outro.
- **Hábitos pessoais** sorteados: roer unha, mexer no cabelo, balançar a perna, estalar
  os dedos, ajeitar o óculos. Cada morador tem dois ou três, sempre os mesmos.
- **Fadiga e estado**: fim de expediente anda arrastado; com fome fica irritado; bêbado
  perde o equilíbrio; ferido protege a parte machucada.
- **Nada de repetição visível**: o diretor de animação evita que duas pessoas lado a lado
  façam o mesmo clipe no mesmo instante (variação de tempo, velocidade e espelho).
