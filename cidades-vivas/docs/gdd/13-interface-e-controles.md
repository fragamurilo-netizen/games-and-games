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
- O save guarda **o mundo inteiro**: os ~34 mil moradores com memória, relações, saúde e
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
