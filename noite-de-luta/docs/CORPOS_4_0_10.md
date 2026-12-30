# Corpo, impacto e marcas da luta na 4.0.10

## O que muda no jogo

A prévia, a entrada e o combate usam a mesma ficha. O jogador continua usando os controles do editor e pode manter os ajustes de foto da 4.0.9. Os tipos se misturam gradualmente. Um peso-pesado alto e seco pode ter menos volume na cintura que um atleta mais baixo da categoria anterior.

* `athlete_build.gd` combina seis perfis. Usa estatura relativa à divisão, massa habitual, massa magra estimada, estrutura, idade e os controles de músculo e gordura. Há curvas próprias para os corpos femininos. Os valores são parâmetros visuais, sem valor clínico.
* `human_shape.gd` e `human_fit.gd` tratam tronco, pelve, pescoço, costas, extremidades e assimetria. As medidas de foto e os eixos que o usuário alterou têm prioridade. A altura real usada para calcular o volume fica separada da escala do enquadramento. Abrir o estúdio antes de entrar na luta já não altera o resultado do cálculo.
* Cada sexo tem um novo mapa de 512 × 512. Os três canais guardam o relevo magro, musculoso e pesado derivado da malha do jogo. A intensidade do abdômen chega a zero. Os arquivos são reproduzíveis com `python3 tools/corpo3d/assar_perfis.py`, com NumPy, SciPy e Pillow.
* `tissue_response.gd` calcula compressão e retorno amortecido a partir da zona, força e idade do contato em até 180 ms. A onda é mais ampla em regiões macias. O calção acompanha o quadril e cada coxa e responde ao impulso. A trama é mais fosca no MMA e o boxe mantém o cetim. Cabelos compridos e presos usam mechas de comprimentos diferentes e menos geometria no celular.
* `fight_stage_2d.gd` posiciona o leque de gotas de acordo com o corte. A gravidade e o arrasto levam cada gota ao primeiro dos dois troncos que ela toca ou à lona. Uma gota interceptada deixa de aparecer no ar e não volta a sujar o chão. As colisões usam volumes aproximados, com a orientação do tronco, inclusive no chão.
* `body_wear.gd` guarda até seis depósitos localizados por atleta na memória da luta. A luva suja pode transferir sangue sem abrir outro corte. As manchas próximas se unem, a borda seca antes do centro e o córner limpa parte do resíduo. As marcas do pano e da lona persistem. Os lotes 3D continuam limitados a 110 partículas de sangue e 96 marcas na lona. O modo com movimento reduzido dispensa os respingos secundários. Os dois filtros sem sangue ocultam também os depósitos.
* Os dados de contato e desgaste pertencem à apresentação e à reprise. Não mudam pontuação, saúde da carreira ou resultado da luta. Quadros antigos sem os novos campos começam sem depósitos. Não houve migração do save.

## Comparações visuais

Use Godot 4.7.2 em GL Compatibility. As fichas usadas nas capturas são de adultos fictícios gerados pelo jogo. Para comparar uma revisão anterior com a atual, execute a mesma ferramenta nas duas árvores de projeto importadas, apontando para o caminho absoluto do script atual.

```bash
godot --audio-driver Dummy --resolution 1600x900 --script res://tools/morphology_sheet.gd -- /tmp/corpos --color
godot --audio-driver Dummy --resolution 1280x760 --script res://tools/contact_damage_sheet.gd -- /tmp/dano
```

Os quatro primeiros são M77, F57, M120 e M61 na ordem da primeira sessão de estúdio, com a mesma iluminação e câmera ortográfica. Os demais preservam a altura relativa dentro da mesma escala em todas as vistas. A série cinza desliga o cabelo e a cor do material, preservando o recorte da roupa. A série em cores repete as mesmas oito fichas.

| Divisão | Altura em cm | Peso habitual em kg | Idade |
|---|---:|---:|---:|
| F52 | 156 | 54 | 24 |
| F57 | 175 | 60 | 28 |
| F61 | 162 | 66 | 31 |
| F66 | 169 | 72 | 36 |
| M61 | 173 | 65 | 26 |
| M77 | 170 | 84 | 33 |
| M93 | 188 | 99 | 29 |
| M120 | 184 | 118 | 38 |

A sequência de dano usa dois atletas M77 e quatro golpes roteirizados. O ensaio fornece fluxo, lesão e inchaço para tornar a comparação reproduzível. O palco do jogo calcula o instante do contato, a transferência, o voo e os pontos de queda. As imagens mostram o resultado visual e não estimam a frequência de cortes numa luta normal.

## Medição de desempenho

Linux, Mesa llvmpipe com quatro threads, janela de 390 × 844, OpenGL Compatibility, Godot 4.7.2. Para cada nível, em um processo novo, use de 0 a 3 no último argumento.

```bash
LP_NUM_THREADS=4 LIBGL_ALWAYS_SOFTWARE=1 MESA_SHADER_CACHE_DISABLE=true godot --rendering-method gl_compatibility --resolution 390x844 --disable-vsync --max-fps 0 --audio-driver Dummy --script res://tools/arena_fps_probe.gd -- 0
```

Dois M77, semente 237, mesma sequência de posições e golpes. O passo de simulação de 50 ms é independente do tempo de renderização. A sonda descarta 13 quadros e registra 54 intervalos entre desenhos. A tabela usa a mediana das taxas de três blocos de 18 quadros e a mediana de VmRSS do processo, em MiB. A sequência mede a arena em uso normal. Não mede uma saturação de partículas. O renderizador por software usa memória do sistema e o perfil de computador. Não há medição em telefone físico ou previsão de desempenho de uma GPU móvel.

| Qualidade | Resolução interna | FPS 4.0.9 | FPS 4.0.10 | MiB 4.0.9 | MiB 4.0.10 |
|---|---|---:|---:|---:|---:|
| Desempenho | 289 × 625 | 15,10 | 15,22 | 1550,5 | 1559,6 |
| Equilibrado | 359 × 776 | 3,78 | 3,72 | 1694,3 | 1705,0 |
| Alto | 437 × 945 | 2,00 | 1,98 | 1812,2 | 1824,2 |
| Ultra | 554 × 1198 | 1,62 | 1,60 | 1886,4 | 1895,7 |

Nesta execução as mudanças de FPS ficaram entre −1,61% e +0,78%, menores do que a variação entre os blocos de uma mesma execução. A memória residente subiu de 9,2 a 12,0 MiB. A mediana de chamadas de desenho se manteve em cada nível.

## Verificações e limites

* `body_profiles_probe.gd` compara os seis perfis em ambos os sexos, a mistura dos relevos, o volume após abrir o estúdio, a ficha serializada e o gerador aleatório. `limb_contour_probe.gd` verifica as extremidades. `shorts_impact_3d_probe.gd` testa o tecido a 30, 60 e 120 Hz.
* `liquid_probe.gd` confere voo livre, interceptação em profundidade, depósito único, revisão espelhada, passagem entre quadros, limpeza, limites e filtros. `impact_probe.gd` e `damage_probe.gd` cobrem o contato e o histórico de dano.
* As verificações de contato a 60 Hz cobriram 48 lances de MMA e 48 de boxe. As 13 capturas de guarda, chutes e chão repetiram câmera e quadro da 4.0.9. O teste de caimento percorreu 162 moldes. Os saves 3.99.0 e 3.48.0 abriram e avançaram quatro semanas. A simulação de 26 semanas preservou a referência `6485df4094777e06`, com 613 lutas.
* Na guarda de chão, a distância da malha do joelho superior à lona variou de 6,18 a 11,26 cm nos três pares, antes dos deslocamentos locais do shader. A pose anterior já deixava uma folga. Ainda há uma fresta no cós em algumas extensões do tronco e uma transição perceptível entre a raiz e as mechas em close. As fotos isoladas não garantem ausência de interseções em todas as fases.
* A deformação é uma aproximação em tempo real. As gotas testam tronco e chão, sem colisão individual com dedos, braços ou cabelo. A cor de base dos joelhos e a convenção invertida do canal das veias continuam pendentes para a etapa específica de pele.
