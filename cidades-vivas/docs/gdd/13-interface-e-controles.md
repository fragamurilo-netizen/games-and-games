# 13. Câmera, interface e controles

Jogo só para um jogador, sem modo online e sem suporte a mods (decisão do dono).

## 13.1 Câmera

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

### Primeira pessoa (opção)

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
- Cenas de intimidade e cinemáticas voltam para a câmera de terceira pessoa.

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
  zoom, Q/E giram câmera, teclas de atalho para celular, mapa, inventário, agachar, correr.
- **Controle** (suporte completo): analógico esquerdo anda, direito mira e gira câmera,
  gatilhos atiram e aceleram, roda de interação no botão de ação.
- **Direção**: acelerar, frear, ré, freio de mão, buzina, farol, pisca, câmera de ré.
- Todas as teclas remapeáveis.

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
