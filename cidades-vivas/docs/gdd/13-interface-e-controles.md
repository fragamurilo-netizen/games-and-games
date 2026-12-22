# 13. Câmera, interface e controles

Jogo só para um jogador, sem modo online e sem suporte a mods (decisão do dono).

### Atalhos da partida em Costa Verde

Em **Novo jogo**, escolha **Maré Alta** para a campanha ou **Vida Livre** para começar sem objetivos da história. Arraste o modelo para girar. O clique duplo alterna entre corpo e rosto. Salve até quatro combinações na aba **Modelos**. O **F5** salva a partida.

| Comando | Ação |
|---|---|
| **M** | Escolher destino e marcar a rota do GPS |
| **E** | Usar a ação indicada no mundo, entrar, conversar, bater ponto ou atender o chamado |
| **J → Bico → Faculdade** | Localizar o campus. Na recepção, use **E** para se matricular. Compareça às aulas e avaliações nos ambientes indicados |
| **J → Bico → Carreiras** | Reservar uma escala. Entre no térreo da unidade e use **E**. Nas etapas externas, siga o GPS e use **E** no endereço. Volte à unidade para concluir |
| **J → Match → Família** | Planejamento familiar, casa, escola e convívio |
| **J → Saúde** | Conferir necessidades, localizar academia, trocar de roupa ou abrir os cuidados pessoais |
| **J → Telefone** | Chamar polícia, SAMU ou bombeiros no local do jogador |
| **O** | Editar e vestir um conjunto a pé, com as mãos livres e fora do expediente |
| **N**, **X**, botões esquerdo e direito | Com os punhos selecionados, alternar estilo, golpe forte, golpe rápido e guarda |

Caixa e hotelaria aceitam candidatos sem curso. Nos demais cargos, a matrícula ativa libera o estágio e o diploma permite assumir o cargo. A tarefa da vez fica em **Carreiras**. Para interromper um atendimento em campo como médico ou bombeiro, aperte **E** outra vez. Sair do alcance também interrompe a intervenção.

## 13.1 Câmera

A partida usa a vista isométrica a pé, em veículos, a cavalo e dentro das construções.
Gire com **Q** e **R** ou arraste com o botão do meio. A roda ajusta o zoom.
Use **PgUp** e **PgDn** ou **Ctrl** com a roda para inclinar. **Home** e o clique duplo
do botão do meio restauram o ângulo isométrico mais próximo. As cenas dirigidas da
campanha podem mudar o enquadramento enquanto a simulação está pausada. Ao devolver
o controle, o jogo recupera o ângulo e o zoom anteriores.

### Diretrizes visuais

- **Isométrica ortográfica** (38°, base atual), gira de 90 em 90° e também livre (com tecla
  segurada), zoom contínuo de **"maquete da cidade" (~400 m de vista)** até **meio metro do
  personagem**.
- **Inclinação dinâmica no zoom perto**: a câmera desce suavemente para 25° para mostrar
  rosto e expressão em conversa, intimidade e cinemáticas.
- **Câmera de ação**: em combate e perseguição, aproxima, segue a direção do movimento e
  dá leve tremor no impacto. Em direção rápida, afasta para ver a rua à frente.
- **Oclusão**: prédio do jogador revela o andar em que ele está (cap. 1.7); árvores e
  postes entre câmera e jogador ficam translúcidos; nunca se vê dentro de prédio fechado.
- **Modo foto**: câmera livre, profundidade de campo, filtros, hora do dia, esconder HUD.
- **Cinemáticas** da história usam a mesma câmera com cortes, para não trocar de linguagem.

### Primeira pessoa (proposta futura)

- Tecla (ou menu) alterna entre a câmera isométrica e a **primeira pessoa**, a pé, dentro
  de veículos, em interiores e em conversas.
- Na primeira pessoa o jogador vê **o próprio corpo** (mãos, braços, pernas ao olhar para
  baixo, reflexo no espelho), com balanço natural de cabeça no andar e na corrida, e
  animações próprias de mãos para abrir porta, pegar objeto, recarregar, dirigir (volante
  e painel completos), usar o celular.
- O mundo precisa aguentar o olhar de perto: texturas, rótulos, rostos e interiores são
  feitos para essa distância (cap. 3 e 7.7), e a regra de interiores fechados (cap. 1.7)
  continua valendo, porque na primeira pessoa só se vê o que os olhos veem.
- Mira com retícula discreta, campo de visão ajustável (70°–100°), opção para reduzir
  enjoo (menos balanço de cabeça).
- Ao fim de uma cinemática, o jogo restaura o enquadramento anterior.

## 13.2 Interface

Linguagem visual do `ESTILO.md` (painéis escuros translúcidos, Barlow, coral e verde-água).

| Elemento | Detalhe |
|---|---|
| **HUD mínimo** | minimapa, hora, dinheiro, estrelas, vida e fôlego só quando mudam; some sozinho parado |
| **Roda de interação** | ao clicar em pessoa ou objeto, uma roda radial com as ações possíveis no contexto, agrupadas (social, romance, hostil, usar, pegar) |
| **Ficha (dossiê)** | o que o jogador **sabe** de cada pessoa: nome, apelido, onde mora, onde trabalha, relação, traços descobertos, segredos descobertos. Nada é revelado sem ter sido aprendido |
| **Necessidades** | 12 barras do próprio personagem num painel recolhível, com alerta só quando críticas |
| **Celular** | cap. 6.8; abre por cima do jogo, que continua rodando |
| **Mapa grande** | todo o estado, camadas (ruas, bairros, transporte, territórios de facção, imóveis, conhecidos), marcadores, GPS com rota de carro, ônibus ou a pé |
| **Inventário** | por bolsos e mochila com peso e volume reais; arma escondida ou à mostra |
| **Diário** | missões, arcos ativos, pessoas importantes, linha do tempo do que aconteceu |
| **Avisos** | barra colorida à esquerda (atual); notícias, mensagens, fama, crime visto |

Sem marcadores flutuantes exagerados: o mundo comunica (fumaça no incêndio, sirene, gente
correndo, olhar do NPC). Opção de acessibilidade liga indicadores extras.

## 13.3 Controles

- **Teclado e mouse** (principal): WASD anda, mouse aponta e mira, clique interage, roda dá
  zoom, Q/R giram a câmera, teclas de atalho para celular, mapa, inventário, agachar, correr.
- **Controle** (suporte completo): analógico esquerdo anda, direito mira e gira câmera,
  gatilhos atiram e aceleram, roda de interação no botão de ação. O **DualSense** (controle
  do PS5) é controle de primeira classe, com tudo o que ele tem de especial (13.3.1).
- **Direção**: acelerar, frear, ré, freio de mão, buzina, farol, pisca, câmera de ré.
- Todas as teclas e botões remapeáveis.
- O jogo inteiro, do menu inicial aos créditos, dá para jogar **só com o controle**, sem
  tocar no teclado nem no mouse. Nenhuma tela, minijogo ou missão depende do mouse.

### 13.3.1 DualSense

Requisito do dono: o jogo tem de ser jogável com o DualSense, por USB e por Bluetooth, e
aproveitar o controle em vez de tratá-lo como um controle genérico.

**Reconhecimento e ícones**
- Ligou o DualSense, o jogo reconhece sozinho e troca **todos** os ícones de botão da tela
  (dicas, menus, tutoriais, celular) para os símbolos do PlayStation: Xis, Círculo,
  Quadrado, Triângulo, L1/R1, L2/R2, L3/R3, Create, Options, touchpad e botão PS.
- Mexeu no teclado ou no mouse, os ícones voltam para as teclas na hora; pegou o controle de
  novo, voltam para o DualSense. Nada de reiniciar nem de escolher em menu.
- Controle desconectado no meio do jogo: pausa na hora com o aviso "Controle desconectado".
- Bateria fraca: aviso discreto no canto, uma vez.

**Mapa padrão (a pé)**

| Botão | Ação |
|---|---|
| Analógico esquerdo | andar (inclinação define andar, trotar) |
| L3 | correr (alterna) |
| Analógico direito | mirar ou, com R1, girar e inclinar a câmera |
| R3 | restaurar o ângulo isométrico |
| Xis | interagir / confirmar (segurar abre a roda de interação) |
| Círculo | agachar / cancelar / voltar |
| Quadrado | golpe, empurrar, pegar do chão |
| Triângulo | entrar e sair de veículo, chamar táxi (segurar) |
| L2 | mirar ou guarda alta na luta |
| R2 | atirar ou golpe forte |
| L1 / R1 | roda de armas e itens / recarregar |
| Direcional | atalhos: ↑ celular, ↓ inventário, ← binóculo, → lanterna |
| Touchpad | toque: mapa; deslizar para os lados: troca de aba no mapa e no celular |
| Options | pausa e menu |
| Create | abrir o mapa |

**Mapa padrão (dirigindo)**: R2 acelera, L2 freia e dá ré, Quadrado é o freio de mão,
L3 buzina (segurar: sirene em viatura), R3 restaura o ângulo isométrico, direcional liga farol e pisca,
Triângulo sai do veículo, touchpad abre o mapa com a rota.

**Gatilhos adaptáveis** (resistência e vibração do L2 e do R2), com dados por arma e por
veículo em JSON (`data/items.json` e `data/vehicles.json`, campo `gatilho`):
- Armas: pistola tem um ponto de resistência e "estalo" no disparo; revólver, gatilho
  duro e longo; automática vibra no R2 enquanto atira; arma sem munição deixa o R2 frouxo,
  sem resistência. Faca e soco: R2 leve, com tranco curto no impacto.
- Veículos: freio (L2) endurece quando a roda trava; acelerador (R2) vibra quando a roda
  patina na chuva ou na areia; moto e carro velho com resistência diferente de carro novo.
- Ofícios e atividades: puxar a vara de pesca, remar, puxar o arco, apertar a ferramenta.
- Opção de intensidade: Desligado, Leve, Normal, Forte.

**Vibração detalhada (háptica)**: o controle "conta" o chão e o mundo.
- Passos com textura diferente: areia, pedra portuguesa, asfalto, barro, piso de casa.
- Chuva fina ou forte batendo, trovão próximo, motor ligado e marcha trocando, buraco e
  quebra-mola, ondas na lancha e no jet ski.
- Golpe recebido do lado de onde veio; tiro perto; coração acelerado com pouca vida.
- Celular vibrando no bolso quando chega mensagem ou ligação.
- Opção de intensidade separada da dos gatilhos.

**Barra de luz**
- Cor padrão: azul do mar de Porto Aurora; muda com a cidade em que o jogador está.
- Procurado pela polícia: pisca vermelho e azul no ritmo da sirene, mais rápido com mais
  estrelas.
- Pouca vida: pulsa vermelho fraco. Opção para desligar a barra de luz.

**Alto-falante e microfone**
- Ligação no celular do jogo sai pelo alto-falante do controle, como um telefone de
  verdade; notificação do celular também (opção: desligar ou mandar para a TV).
- O microfone do controle não é usado (o jogo não tem online nem comando de voz).

**Giroscópio (opcional)**: mira fina com o movimento do controle, ligada só enquanto o
L2 estiver apertado, com sensibilidade ajustável. Desligado por padrão.

**Técnico**
- O Godot lê o DualSense como controle comum (analógicos, botões, gatilhos, touchpad
  como clique). Gatilhos adaptáveis, háptica detalhada, barra de luz e alto-falante
  precisam de um módulo próprio (GDExtension) que fala com o controle; o que o Godot da
  versão em uso já expuser sozinho é usado direto. Conferir isso no marco 1.
- Todos os efeitos passam por um único `Rumble` / `PadFx` com perfis em JSON
  (`data/pad_fx.json`): o código pede "passo_areia" ou "gatilho_pistola", nunca valores
  soltos. Controle comum (Xbox e outros) recebe a versão simples: vibração de dois motores.
- Por USB tudo funciona; por Bluetooth, o que o sistema permitir (o jogo detecta e avisa
  no menu de opções quando algum efeito não está disponível).
- Teste automático: toda ação do jogo tem botão no mapa padrão, nenhum botão tem duas
  ações no mesmo contexto, e toda tela tem foco navegável pelo direcional.

## 13.4 Tempo e ritmo

- 1 s real = 1 min de jogo (atual); opção de dia mais longo (1 s = 30 s de jogo).
- **Acelerar o tempo** dormindo, esperando ou em atividades longas (trabalho pode ser
  jogado ou "pulado" com resultado simulado).
- **Pausa** com menu; **pausa tática** opcional em combate (mirar com o tempo lento).

## 13.5 Salvar

- Salvamento manual em casa, em hotel ou em qualquer cama alugada; automático a cada
  hora de jogo e ao trocar de cidade.
- O save guarda **o mundo inteiro**: os ~315 mil moradores com memória, relações, saúde e
  bens, prédios danificados, sangue não limpo, lojas abertas e fechadas, preços,
  territórios. Formato binário compactado com versão (para atualizações do jogo).

## 13.6 Opções e acessibilidade

- Gráfico (resolução, sombras, densidade de multidão, distância de visão, qualidade de
  ragdoll e sangue), áudio por canal, idioma das legendas.
- **Conteúdo**: violência (Contida, Realista, Brutal), intimidade (Realista, Só sugestão,
  Desligado), linguagem forte, drogas visíveis. As regras de menores (cap. 7.5) não têm
  opção: são fixas.
- Legendas com nome de quem fala, tamanho e fundo; daltonismo; mira assistida; tempo de
  reação maior em minijogos; texto ampliado.

## 13.7 Acabamento de primeira (régua: os melhores jogos AAA; identidade própria)

A referência é o **nível de polimento** dos melhores jogos de mundo aberto atuais. A
**identidade visual é nossa**: Brasil, litoral, pôr do sol de Porto Aurora, nada copiado.

**Identidade**
- Direção de arte "**Costa Verde**": fotografia de fim de tarde, tipografia condensada
  forte (Barlow Condensed) com texto corrido em Barlow, acentos coral `#ff6b4a` e
  verde-água `#3cc8c0`, fundo escuro com vidro fosco. Ícones desenhados em traço único
  próprio, nunca de pacote genérico.
- Tela inicial e de pausa com **fotografias do próprio mundo** (modo foto) em vez de menu
  sobre fundo chapado; títulos grandes, muito espaço vazio, hierarquia clara.

**O que é proibido (cara de "feito às pressas")**
- Botões cinza padrão do motor, bordas de 1 px sem intenção, sombras pesadas, gradientes
  aleatórios, emojis, fontes misturadas, texto centralizado em tudo, ícones de tamanhos
  diferentes, painéis que aparecem sem animação, tooltips que piscam, listas sem espaço.
- Números sem formato (sempre `R$ 1.250,00`, `14:35`, `3,2 km`).
- Qualquer tela sem estado de foco para controle e teclado.

**Movimento**
- Toda transição de interface anima (entrada 180–240 ms com desaceleração; saída mais
  rápida); nada pula. Números de dinheiro rolam até o valor; estrelas pulsam ao subir.
- O HUD **respira** com o jogo: some parado, volta em ação, escurece em cena íntima e em
  cinemática.

**Interface no mundo (diegética) sempre que possível**
- O celular é um objeto na mão do personagem e a tela dele é a interface.
- O GPS no carro aparece no painel e no minimapa ao mesmo tempo.
- Placas, letreiros, cartazes e o rádio informam; o HUD só completa.

**Processo de qualidade**
- Cada tela passa por **revisão por foto** (tool `preview_ui`, a criar) em 1080p, 1440p e
  4K, em teclado e controle, antes de entrar.
- Guia de estilo de interface em `docs/ESTILO.md` com medidas, espaçamentos (grade de 8 px),
  tamanhos de fonte, cores, estados (normal, foco, pressionado, desativado) e animações.
- Teste com pessoas: alguém que nunca jogou precisa achar o celular, o mapa e a roda de
  interação sem ajuda.

## 13.8 Game design como primor

Princípios que valem para todo sistema:
- **Uma regra, muitas histórias**: preferir sistemas que se combinam a conteúdo escrito
  uma vez.
- **Ler o mundo, não o HUD**: o jogador entende o que está acontecendo pelo comportamento
  das pessoas e das coisas.
- **Toda ação tem resposta**: visual, sonora e social, imediata e depois.
- **Profundidade sem fricção**: o básico em um clique; o avançado para quem procura.
- **Respeito ao tempo do jogador**: nada de tarefa repetida sem motivo, deslocamento longo
  sempre com opção (táxi, ônibus, viagem rápida pela rodoviária ou aeroporto).
- **Testar jogando**: cada marco termina com sessões de jogo gravadas e uma lista de
  atritos corrigidos antes do próximo.
