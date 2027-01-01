# Da entrada ao toque de luvas

CagePulse MMA 4.54.0, código 317. A comparação parte da 4.53.0 no commit `7a03df6`. A câmera acompanha os atores do próprio palco. Nenhum trecho requer um vídeo pré-gravado.

## Onde olhar numa luta

Em um evento com apresentação e caminhada em 3D, acompanhe o atleta que sai do portal. Se ele fizer sombra, o ombro começa a reta, a outra mão protege o rosto e a guarda se recompõe antes do próximo braço. Há variações para esquiva, punho erguido, saudação, capuz, mão na orelha, respiração e giro dos ombros. A travessia da câmera acompanha o gesto, passa pela equipe e mostra a escada por cima do ombro. A mão sobe em arco à frente do corpo. Ao frear, o atleta assenta a perna de apoio e para na base dele.

A ficha do confronto sai antes da encarada. O enquadramento considera a posição das duas cabeças no mundo e a proporção da tela. O plano abre para as luvas se encontrarem. No anúncio do resultado, o limite de cima acompanha a luva erguida. A placa da entrada ocupa menos espaço em tela larga e a legenda da cerimônia fica no alto.

O árbitro olha para cada canto, articula a boca e marca a largada. Ao ver uma desistência, aproxima-se, separa os dois, abre os braços e volta a atenção ao atleta que bateu. A câmera segura o detalhe da chave até a reação e abre para mostrar o sinal acima dos dois lutadores. Um ângulo de arquivo escolhido manualmente tem prioridade. A reprise conserva a expressão. Não há gravação de voz nova. A limitação da velocidade vale também na diagonal. O tempo da intervenção visual não decide o resultado esportivo.

## O que liga em cada perfil

- **Desempenho** dispensa os novos volumes e o canhão de acompanhamento das cenas.
- **Equilibrado** usa os fachos simples e, com cinema, um refletor sem sombras extras durante a apresentação.
- **Alto e Ultra com cinema** calculam quanto ar iluminado existe entre a câmera e a primeira superfície opaca. O palco tem três pares de fachos no corredor, dois no portal e dois na chegada à escada. A treliça acima do octógono tem oito fachos e um foco de acompanhamento nas cenas. A cor de cada canto aparece com mais força no ar do que na pele.
- **Reduzir movimento** mantém os fachos do corredor parados e desativa os gestos extras, o close móvel da encarada e o refletor de acompanhamento. Pular a apresentação restaura a iluminação da luta. A entrada tem iluminação própria mesmo sem o foco de apresentação.

Em `shaft_volume.gdshader`, a face de saída limita a região desenhada. A interseção com um tronco de cone dá a distância atravessada. A profundidade da imagem, reconstruída para OpenGL ou Vulkan, corta o percurso no primeiro sólido. Três amostras de Gauss estimam a luz espalhada nesse intervalo, com queda suave nas bordas e no piso. O método não simula fumaça em toda a arena nem cria sombras volumétricas atrás de cada objeto. Transparências sem escrita de profundidade não bloqueiam o feixe como um sólido.

`show_lights.gd` lê os participantes da cena e aponta a luz e o feixe para a mesma marca. A origem fica na treliça e acompanha o giro da arena. A troca de cena e o salto da cerimônia devolvem a luz da casa pelo mesmo caminho usado no início da luta. O piso da passarela fica 0,018 unidade acima do disco da arena para eliminar a disputa de profundidade e agora vai até o primeiro degrau.

## Resultados pareados

| Medida | 4.53 | 4.54 |
|---|---:|---:|
| Paradas na base correta, em 78 ensaios | 39 | 78 |
| Retas completas na sombra, em 12 ensaios | 0 | 12 |
| Maior giro do braço entre amostras a 30 Hz | 79,35° | 22,12° |
| Centros de cabeça perto da borda, M77 a 960 × 540 | 8 | 0 |
| Centros de cabeça perto da borda, F57 a 390 × 630 | 41 | 0 |
| Quadros com câmera de luta antes da hora, por cenário | 34 | 0 |
| Separação horizontal média dos rostos na encarada, tela larga | 9,7% | 19,1% |
| Separação horizontal média dos rostos na encarada, tela estreita | 18,7% | 41,7% |
| Avanço do árbitro antes da reação à finalização | 1,20 U | 0 U |
| Pico de velocidade do árbitro 3D na finalização, a 60 Hz | 54,07 U/s | 15,50 U/s |

As três primeiras medidas usam os alvos antes da cinemática inversa. Em cada cenário de encontro, a sonda projeta os centros das duas cabeças durante 302 quadros. A região útil vai de 4,6% a 95,4% na horizontal e de 7,7% a 74,7% na vertical. A margem inferior reserva espaço para a transmissão. A unidade U é a do palco 3D.

Na finalização a 60 Hz, o sinal começou em 0,783 s e terminou em 1,917 s nos dois cantos. A sonda de vídeo acompanha os centros da cabeça e das duas mãos de 0,78 a 1,90 s. Os 204 pontos projetados em 68 quadros ficaram na faixa de 4% a 96% da largura e 16,5% a 94,5% da altura. Para capturar as cinco imagens de conferência, rode com tela.

```bash
godot --resolution 960x540 --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 --path . --script res://tools/arbitragem_tv_probe.gd -- --out=/tmp/arbitro
```

A prova óptica isola um facho branco em fundo preto. Uma placa preta opaca passa à frente, pelo meio e atrás dele. A última leitura retira a placa. A luminância foi medida no pixel central da imagem de saída. Compare as colunas da mesma linha, pois as duas saídas têm tratamento de cor diferente.

| Renderizador | À frente | Meio | Atrás | Sem placa |
|---|---:|---:|---:|---:|
| OpenGL Compatibility | 0,000 | 0,094 | 0,169 | 0,169 |
| Vulkan Forward+ | 0,000 | 0,290 | 0,384 | 0,384 |

## Como repetir

Use Godot 4.7.2 na pasta `noite-de-luta`. No Linux, um diretório de dados temporário evita que preferências de uma sessão anterior suprimam animações nos testes.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . --import
for teste in presenca_entrada direcao_cenas arbitragem_tv luz_palco
do
  godot --headless --path . --script "res://tools/${teste}_probe.gd"
done
godot --headless --path . --script res://tools/fight_light_probe.gd -- --ultra
godot --headless --path . --script res://tools/direct_stage_probe.gd
```

A prova de pixels exige uma tela. Confira o renderizador efetivamente anunciado pelo Godot, pois o motor pode voltar para OpenGL se faltar um driver Vulkan.

```bash
for modo in gl_compatibility forward_plus
do
  godot --resolution 512x288 --rendering-method "$modo" --audio-driver Dummy --path . --script res://tools/luz_palco_probe.gd -- --optica
done
```

Os ensaios gráficos desta rodada usam Mesa por software no Linux. Não medem taxa de quadros em telefone nem em placa de vídeo dedicada.
