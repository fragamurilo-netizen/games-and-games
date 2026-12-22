# 22. Dia e noite, luz, clima e água

Aprofunda os cap. 1.5 e 12. Régua visual: luz e água no nível dos melhores mundos abertos
atuais, com a identidade "Costa Verde" (cap. 13.7).

## 22.1 Ciclo de dia e noite

- **Sol e lua com posição real** para a latitude do estado e a data do calendário: o dia
  é mais longo no verão, o sol nasce no mar em Porto Aurora e se põe atrás da serra; a lua
  tem fases e ilumina a noite de lua cheia.
- **Céu procedural** (já existe) evolui para: dispersão atmosférica física (azul do meio-dia,
  laranja e rosa do pôr do sol, hora azul), estrelas e Via Láctea longe das cidades,
  poluição luminosa que apaga as estrelas na metrópole, nuvens volumétricas em camadas que
  se movem com o vento e projetam sombra no chão.
- **Momentos de luz** com cara própria: madrugada fria azulada, amanhecer dourado, meio-dia
  duro de sombra curta, fim de tarde coral (a cor da marca), noite urbana de sódio e LED.

## 22.2 Iluminação dinâmica

- **Iluminação global em tempo real** (SDFGI do Godot no exterior; sondas e VoxelGI nos
  interiores) com luz que rebate: parede laranja tinge o cômodo, areia clareia o rosto.
- **Sombras** suaves do sol com cascatas, sombras de contato nos pés e objetos, sombras
  de todas as luzes importantes perto da câmera.
- **Luzes da cidade com dono**: cada poste, letreiro, janela, farol e lanterna existe e
  tem horário; janela acende quando o morador chega em casa e apaga quando ele dorme;
  letreiro de loja apaga quando fecha; poste queimado é consertado pela prefeitura
  (ou não, na periferia). Apagão desliga tudo de verdade (cap. 12.4).
- **Luz de veículo**: faróis com cone e poeira na luz, lanterna de freio refletindo no
  asfalto molhado, sirene pintando as fachadas de azul e vermelho.
- **Luz de interior** por tipo (cap. 14.6) e **luz de fogo** tremulando (lareira, fogueira,
  incêndio), com fumaça iluminada.
- **Atmosfera**: neblina volumétrica (Serra Azul), poeira no ar seco (Planalto), fumaça de
  queimada, raios de sol entre árvores e prédios, calor tremendo sobre o asfalto.
- **Exposição e olho**: adaptação ao sair de lugar escuro para o sol, brilho suave nas
  luzes fortes, reflexos em tempo real em poças, vidro e carro.

## 22.3 Clima dinâmico

**Sistema regional**: massas de ar e frentes atravessam o mapa contínuo; o tempo muda aos
poucos e de forma diferente em cada região (cap. 1.5). Previsão do tempo na TV e no celular
acerta na maioria das vezes.

| Fenômeno | Como aparece | Efeito no jogo |
|---|---|---|
| Sol forte | sombras duras, calor no asfalto | praia cheia, suor, mais brigas, desidratação |
| Nublado | luz difusa, cores frias | ruas normais |
| Garoa | chuva fina, asfalto brilhando | guarda-chuvas abertos, trânsito lento |
| Temporal de verão | nuvem escura, vento, raios, trovão com atraso real pela distância | alagamento, queda de árvore, apagão, gente correndo para marquise |
| Chuva equatorial | cortina d'água diária na Ribeira | rio sobe, barcos param |
| Neblina | visibilidade de 15–200 m | acidentes, furtividade fácil |
| Frio e geada | geada no gramado, respiração visível | lareira, casacos, festival de inverno |
| Seca | céu amarelado, poeira, umidade baixa | queimadas, problemas respiratórios |
| Vento forte | árvores dobrando, lixo voando, mar agitado | ressaca, bandeira vermelha, barcos no porto |
| Ressaca do mar | ondas grandes na orla | calçadão alagado (cap. 12.4) |

**Superfícies respondem**: chão escurece e reflete na chuva, poças se formam onde o terreno
é baixo e secam aos poucos depois, lama nas ruas de terra, roupas e cabelos molham, gotas
escorrem no vidro do carro e o limpador funciona, pegadas molhadas no piso dos prédios.

**Pessoas respondem**: abrem guarda-chuva, cobrem a cabeça com bolsa, correm para abrigo,
mudam de roupa pela estação, ficam em casa com tempo ruim, vão à praia com sol.

## 22.4 Água realista

**Mar**
- Ondas simuladas por espectro (soma de muitas ondas de tamanhos diferentes, no estilo
  FFT) com altura e direção vindas do vento e do swell do clima; ondas que **quebram** na
  arrebentação de verdade, com espuma, de forma que o surf (cap. 15) use a mesma onda que
  se vê.
- Maré com nível real ao longo do dia (a faixa de areia cresce e encolhe), correntes de
  retorno visíveis como faixa mais escura.
- Cor por profundidade e fundo (verde-claro na areia, azul-escuro no fundo, marrom perto
  do rio), transparência, cáustica de luz no fundo raso, reflexo do céu e da cidade.
- Espuma na arrebentação, em volta das pedras, no rastro dos barcos e jet skis.
- Embaixo d'água: luz filtrada, partículas, visibilidade por região, peixes e recifes.

**Rios, lagos e piscinas**
- Rio com correnteza que arrasta objetos e pessoas, cor e turbidez por região, cheia e
  vazante (Ribeira), espelho d'água calmo no lago do Planalto ao amanhecer.
- Cachoeiras com spray, arco-íris no sol e poço para banho.
- Piscinas com cloro, reflexo e onda de quem pula.

**Interação com a água**
- Corpos e objetos boiam ou afundam pela densidade; carros afundam devagar enchendo de
  água; barcos inclinam com o peso e com a onda.
- Ondulação de quem nada, rastro e marola de barco que balança outros barcos, respingo de
  tiro e de queda.
- Chuva cria anéis na superfície; vento cria arrepio na água.

## 22.5 Orçamento técnico

- Godot 4.7 Forward+ com SDFGI, neblina volumétrica, reflexos em espaço de tela e sondas,
  e shaders próprios (`water`, `sky`, `terrain`, `foliage`) já existentes como base.
- Opções de gráfico (cap. 13.6) escalam GI, sombras, nuvens volumétricas e resolução das
  ondas para caber na máquina de referência a 60 qps.
- Fotos de referência a cada marco (`play_test --out`) em 6 horários e 5 tempos, para
  revisar a luz.

## 22.6 Estado (dezembro de 2026)

A data e a latitude determinam a posição do sol e da lua. O céu mostra as fases da lua,
nuvens em movimento, estrelas, Via Láctea e poluição luminosa. Na vista isométrica,
a névoa tem a cor do céu e varia com a distância e o zoom.

O clima inclui neblina matinal, garoa, temporal e arco-íris. A distância do relâmpago
determina o atraso do trovão. O vento move as árvores e as nuvens projetam sombra.

A câmera usa sombras em cascata com filtro suave. Os postes próximos também projetam
sombras. A qualidade selecionada regula exposição automática, reflexos em espaço de
tela, névoa volumétrica e efeitos de lente. O filtro de cor acompanha a hora do dia.
Veja os detalhes e as pendências em `HANDOFF.md`.

Os circuitos dos postes acendem aos poucos conforme a altura do sol, a chuva e a
neblina. A lâmpada visível no braço do poste e o reflexo no chão acompanham esse
acionamento. A luz rebatida nas sombras muda do dourado da manhã para o coral do
fim da tarde. A claridade mínima à noite leva em conta a lua, a chuva e a urbanização.

Até seis vitrines das células geradas dividem as 22 luzes próximas com os postes.
A luz sob a marquise alcança o piso e os pedestres. As fachadas distantes seguem
horários aproximados de casas, escritórios e comércio, com redução de madrugada.
Os vidros continuam opacos e essa simulação independe da presença de cada morador.
O teste `iluminacao_test` verifica horários, cor, posição e quantidade de luzes.
