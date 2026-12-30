# CagePulse MMA 4.14.0 — retratos, músculos e contato

## Onde conferir

Abra **Opções → Gráficos** e escolha **Alto** ou **Máximo** para ver a subdivisão da pele, o relevo muscular e as sombras de estúdio. Em **Jogar → Luta rápida**, escolha dois atletas fictícios sem foto externa, com os bonecos ativados. Compare a pose da pesagem com a encarada. Na luta e na reprise, observe o queixo ao virar a cabeça, o braço de trás ao soltar o direto e a contração do abdômen no golpe de corpo. A opção de lesões continua controlando o sangue e os hematomas.

A ficha usa o estúdio de retratos, com materiais próprios. O cache passou à versão 112 para que os retratos sejam refeitos. Os dados salvos de identidade continuam iguais.

## O que mudou

- **Pescoço e queixo.** O retrato usa a distância em altura e profundidade entre a base do pescoço e o pivô da cabeça de cada malha. A mandíbula tem uma transição sob o queixo, a garganta afina e a nuca abre em direção ao trapézio. O ajuste submentoniano é ignorado em rostos medidos. A alça do top assenta na curva do ombro.
- **Giro.** O osso intermediário recupera parte da seção perdida na mistura das rotações do peito e do crânio. O tendão do lado oposto ao giro recebe mais relevo. Na luta, o movimento continua definindo os alvos da cabeça, dos pés, das mãos e da câmera.
- **Luz.** A luz principal projeta sombra sobre o próprio atleta nos retratos de alta qualidade. O olho tem reflexo da película lacrimal e perde brilho quando a pálpebra incha. Na ficha, os planos da mandíbula, as duas inserções do tendão e a projeção de sombra seguem a orientação da cabeça.
- **Esforço e contato.** A contração usa a pose resolvida, apoio, flexão, alcance e esforço por membro. A compressão superficial é seguida por deformação mais profunda e arraste na direção do golpe. A luz no 2D usa o mesmo tempo de impacto. O movimento reduzido continua respeitado.
- **Dano.** As pálpebras usam pesos de fechamento independentes. O piscar se combina à abertura que resta no olho atingido. A cor e o brilho de cortes e hematomas mudam com o tempo e a umidade. O atendimento reduz o fluxo e deixa marcas visíveis.
- **Sangue.** Filamentos e gotículas finas acompanham o jato inicial. A transferência no clinch e na guarda usa a proximidade da lesão ao tronco. Os quatro pés têm cargas próprias. Ao descolar da lona, a sola retira uma parte da mancha úmida e a deposita nos próximos apoios. Uma pegada não gera uma cadeia de novas pegadas.

A resposta é visual e calculada por pose, marcas e eventos de contato. Não há cálculo clínico de lesões, simulação volumétrica de fluidos ou alteração das regras, dos vencedores ou do formato dos saves.

## Verificação no Godot 4.7.2

Rodar na pasta do jogo após a importação. Os dois últimos testes requerem uma janela.

```bash
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/cervical_3d_probe.gd
godot --headless -s res://tools/faceoff_pose_probe.gd
godot --headless -s res://tools/anatomy_3d_probe.gd
godot --headless -s res://tools/kinetic_muscle_probe.gd
godot --headless -s res://tools/eyelid_damage_probe.gd
godot --headless -s res://tools/liquid_probe.gd
godot --headless -s res://tools/strike_contact_3d_probe.gd -- --hz=30
godot --headless -s res://tools/kick_motion_3d_probe.gd -- --30 --south
godot --headless -s res://tools/technique_probe.gd
godot --headless -s res://tools/technique_probe.gd -- --spatial
godot -s res://tools/design_shots.gd -- --runner=portrait_junction_runner --out=/tmp/cp-ficha
godot --audio-driver Dummy --resolution 480x600 -s res://tools/damage_sheet.gd -- --qualidade=3 --intervalo --out=/tmp/cp-dano
```

| Ensaio | Resultado |
| --- | --- |
| Pescoço | 189 vértices, 36 poses e 6 categorias. A menor área projetada na faixa medida foi 96,4% da pose em pé. A compensação recuperou de 3,4% a 4,86% em média por categoria em relação à mesma pose sem compensação. |
| Encarada e ficha | 8 poses de encarada sem erro de apoio. Ficha em 8 divisões com 3 orientações sem vão na junção medida. |
| Anatomia e esforço | 32 atletas, erro médio de massa de 0,39%. Testes de 140 poses musculares, 105 verificações de ativação e pressão, 102 de luz e 39 de direção sem falha. |
| Contatos | 48 lances em 1.028 quadros e 12 contatos de chutes a 30 Hz. Cada palco completou 188 sequências com 137 impactos marcados. |
| Dano | 115 vértices da pálpebra e 71 de cílios por lado. Comparação dos filtros, atendimento e reprise em 2D e 3D. |
| Sangue | 214 verificações sem janela e 225 com janela. Ensaio controlado de 18 trajetórias, duas impressões e secagem da lona. |
| Regressão | 1.114 scripts, 1.440 lutas, 52 semanas em cada papel e avanço de 4 semanas em saves 4.1.1 e 4.3.0. |

As capturas vieram de Linux com Mesa llvmpipe e GL Compatibility. Os clipes usam eventos controlados, avanço da simulação a 60 Hz e captura a 30 quadros por segundo. Os dois palcos podem ter durações diferentes. Os ensaios não medem desempenho em Windows nem em Android físico. O ensaio da interface ainda registra o aviso de duas instâncias de ObjectDB ao sair.
