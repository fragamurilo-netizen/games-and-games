# O pedido do dono, na íntegra (31/12/2026)

Texto original que abriu a reforma do combate. O andamento está em [COMBATE_REALISTA.md](COMBATE_REALISTA.md).

**CAGE PULSE 4.43.0 — COMBAT REALISM OVERHAUL · OPUS 5.6 EXTRA — MASTER IMPLEMENTATION PROMPT**

Projeto: Cage Pulse. Versão-base: 4.43.0. Modelo: Opus 5.6 Extra.

Objetivo: Elevar drasticamente a qualidade da movimentação, animações, biomecânica, combate, física, inteligência dos atletas e apresentação visual, buscando a naturalidade e a qualidade de gameplay de UFC Undisputed 3, com tecnologias modernas.

Sua missão é realizar uma revisão profunda do Cage Pulse 4.43.0 e implementar uma grande atualização de qualidade. Não quero soluções superficiais, correções isoladas ou animações artificiais que apenas escondam os problemas. Quero um sistema de combate tecnicamente consistente, natural, responsivo, visualmente convincente e integrado.

## 1. Reconstrução da movimentação e biomecânica

Audite todas as animações e sistemas responsáveis pela movimentação dos lutadores. Corrija definitivamente:

- Personagens que se agacham de maneira estranha.
- Joelhos dobrando em ângulos anormais.
- Pernas excessivamente flexionadas durante deslocamentos.
- Quadris quebrando ou girando incorretamente.
- Pés atravessando o chão.
- Pés deslizando sem acompanhar o deslocamento corporal.
- Movimentos abruptos ao mudar de direção.
- Transições artificiais entre caminhada, corrida, defesa e ataque.
- Personagens inclinados excessivamente para frente ou para trás.
- Perda de equilíbrio sem justificativa física.
- Animações que interrompem bruscamente outras animações.
- Movimentação lateral com postura corporal incorreta.

Implementar: sistema de biomecânica corporal consistente; controle de centro de massa e equilíbrio; cinemática inversa (IK) para braços e pernas; foot locking durante movimentos estacionários; foot planting durante deslocamentos; correção dinâmica de postura; controle de orientação dos quadris e ombros; distribuição natural de peso entre as pernas; controle de inclinação corporal; transições procedurais entre estados de movimentação.

Os lutadores precisam parecer atletas humanos reais, não bonecos movimentados por scripts.

## 2. Sistema avançado de animações e transições

Reconstruir o sistema de transições para evitar movimentos abruptos e incompatibilidades entre animações. Implementar: animation blending avançado; motion matching, se compatível com a arquitetura; blend trees contextuais; procedural animation; inverse kinematics; motion warping; pose correction; controle de velocidade das animações; sincronização entre animação e deslocamento real; transições condicionadas à posição dos adversários.

Nenhuma animação deve ser executada isoladamente quando depender da posição, distância, orientação ou postura do adversário. Exemplos: aproximação precisa para iniciar um clinch; mudança de direção sem deslizar; recuo com manutenção da guarda; entrada em queda sem teletransporte; recuperação de equilíbrio depois de um golpe; transição entre defesa, contra-ataque e deslocamento; reposicionamento natural próximo à grade.

## 3. Correção definitiva dos braços e do contato corporal

Realizar uma auditoria específica dos braços, mãos, ombros e articulações. Eliminar: braços girando 360 graus; cotovelos dobrando para direções impossíveis; mãos atravessando o corpo adversário; braços com aparência de exorcismo; ombros deslocados; mãos desconectadas dos punhos; braços atravessando a grade; pegadas que não correspondem ao contato visual; mãos flutuando no clinch; braços que permanecem presos em poses antigas.

Implementar limites articulares anatômicos, restrições de rotação, IK bilateral, correção de colisões e sincronização entre os pontos de contato. As mãos devem efetivamente alcançar e segurar as regiões corretas do corpo adversário.

## 4. Clinch — sistema completamente revisado

O clinch precisa ser uma das partes mais bem trabalhadas do Cage Pulse. Aproximar a experiência de UFC Undisputed 3. Implementar: entradas naturais no clinch; controle de distância e posicionamento; over-under; double collar tie; single collar tie; body lock; thai clinch; controle de cabeça e braços; disputas por posicionamento; joelhadas; cotoveladas; tentativas de queda; defesa de quedas; separação natural; pressão contra a grade; reversões e mudanças de posição.

**REGRA FUNDAMENTAL: os corpos precisam respeitar a distância e o contato físico.** Não permitir que os personagens simplesmente se aproximem e assumam uma animação genérica. A posição dos pés, quadris, ombros, cabeça e mãos deve determinar quais movimentos são possíveis.

## 5. Ground game — reconstrução e expansão

Ampliar significativamente a luta no chão. Implementar um sistema de posições e transições mais profundo, inspirado no UFC Undisputed 3.

Posições: full guard, half guard, side control, north-south, mount, back mount, back control, turtle position, open guard, butterfly guard.

Possibilitar: passagens de guarda; recuperação de guarda; raspagens; reversões; tentativas de finalização; defesa de finalizações; transições entre posições; ground and pound; levantadas técnicas; levantadas explosivas; controle de postura; disputas por posição dominante.

Mudança de guarda: permitir que o atleta alterne entre guardas e posições de maneira contextual, sem teletransportes ou mudanças instantâneas. O corpo precisa acompanhar cada transição com apoio das mãos, pernas, quadris e distribuição de peso.

## 6. Combate em pé — soco e chute

Revisar profundamente a qualidade dos golpes. Cada golpe precisa apresentar: preparação corporal; rotação natural dos quadris; participação dos ombros; transferência de peso; extensão biomecânica correta; retorno à guarda; variações de velocidade; diferentes intensidades; contato visual e físico convincente; reações específicas do adversário.

- Boxe: jab, cross, hook, uppercut, overhand, golpes no corpo, combinações, contra-ataques, golpes durante deslocamentos.
- Chutes: low kick, middle kick, high kick, front kick, side kick, teep, chutes giratórios, chutes com diferentes níveis de potência.

Adicionar diferenças de execução conforme altura, peso, envergadura, atributos, fadiga e estilo de luta.

## 7. Impacto, física e reações

Reformular a interação entre golpes e corpos. Implementar: hit detection preciso; colisões contextualizadas; detecção de regiões corporais; reações específicas por região atingida; deslocamento corporal causado pelo impacto; perda momentânea de equilíbrio; reações de cabeça e pescoço; recuo dos ombros; contração corporal; recuperação de postura; knockdowns contextualizados; física ragdoll controlada; recuperação procedural após quedas.

Um golpe no rosto não pode produzir a mesma reação de um golpe no abdômen ou nas pernas. Evitar reações exageradas, repetitivas ou completamente desconectadas da intensidade do golpe.

## 8. Inteligência corporal e consciência espacial

Cada atleta precisa compreender o ambiente da luta. Implementar consciência espacial para: reconhecer a posição do adversário; evitar colisões desnecessárias; identificar proximidade da grade; ajustar a distância de ataque; evitar caminhar contra o adversário; encontrar espaços para circular; reposicionar os pés; reconhecer oportunidades de ataque; evitar ficar preso em cantos; ajustar a postura conforme a situação.

Os lutadores devem apresentar comportamento adaptativo, não simplesmente executar sequências predefinidas.

## 9. Caminhada, deslocamento e footwork

Corrigir todos os casos de personagens que: patinam pelo octógono; caminham sem movimentar corretamente os pés; deslizam durante mudanças de direção; cruzam as pernas incorretamente; movimentam o tronco sem acompanhar os passos; caminham com joelhos excessivamente dobrados; mudam de posição de maneira abrupta.

Criar um sistema de footwork com: avanço, recuo, deslocamento lateral, movimento diagonal, pivôs, circulação, mudanças de base, controle de distância, passos curtos e longos, ajustes de equilíbrio. A movimentação deve variar conforme postura, fadiga, atributos físicos, estilo de luta e situação tática.

## 10. Expressões faciais e animação secundária

Melhorar drasticamente a expressividade dos atletas. Implementar: piscar naturalmente; olhar direcionado ao adversário; acompanhamento visual da movimentação; movimentos naturais da cabeça; expressões de concentração; expressões de dor; reações de surpresa; tensão facial durante golpes; respiração visível; movimento de mandíbula; reações após impactos; expressões de fadiga.

Olhos não podem permanecer estáticos ou olhar para direções sem sentido. A cabeça e os olhos precisam acompanhar o contexto da luta.

## 11. Gráficos e apresentação dos lutadores

Realizar uma revisão visual geral. Melhorar: modelos 3D, materiais de pele, texturas, cabelos e barbas, uniformes, luvas, anatomia, iluminação, sombras, reflexos, suavidade das animações, qualidade de renderização.

Corrigir especificamente a apresentação pré-luta: nome do atleta deformando na camisa; bandeira e país distorcidos; elementos gráficos acompanhando incorretamente o movimento do tecido; texturas tremendo; problemas de clipping; problemas de deformação do uniforme. Nomes, bandeiras e elementos gráficos precisam permanecer legíveis e estáveis.

## 12. Personalidade de movimentação dos atletas

Os lutadores não devem parecer cópias uns dos outros. Criar diferenças de movimentação considerando: altura, peso, envergadura, massa muscular, mobilidade, flexibilidade, velocidade, aceleração, equilíbrio, condicionamento, estilo de luta, experiência.

Um striker, wrestler, kickboxer e grappler precisam apresentar diferenças perceptíveis na postura, movimentação e execução técnica.

## 13. Testes automatizados e controle de qualidade

Criar uma rotina de testes para todas as animações e interações. Testar sistematicamente:

1. Caminhada e corrida.
2. Mudanças de direção.
3. Entradas e saídas de clinch.
4. Clinch na grade.
5. Sequências de socos.
6. Sequências de chutes.
7. Combinações.
8. Quedas.
9. Transições no chão.
10. Passagens de guarda.
11. Levantadas.
12. Knockdowns.
13. Recuperações.
14. Interações entre atletas de diferentes alturas e pesos.

Criar verificações para identificar: articulações em ângulos impossíveis; pés atravessando o chão; penetração entre corpos; colisões incorretas; deslizamento dos pés; transições abruptas; perda de sincronização; animações interrompidas; poses incompatíveis.

Criar uma ferramenta interna de visualização de esqueletos, articulações, colisões, pontos de contato, trajetórias e estados de animação.

## 14. Desempenho e estabilidade

Toda melhoria precisa preservar a estabilidade e a responsividade do jogo. Otimizar animações e cálculos de IK; evitar processamento redundante; otimizar colisões; evitar alocações desnecessárias; melhorar sincronização entre física e animação; evitar quedas de FPS; preservar compatibilidade com os sistemas existentes; não sacrificar a qualidade visual desnecessariamente.

## 15. Execução e entrega

Trabalhe com autonomia técnica.

1. **Diagnóstico.** Mapeie a arquitetura, os sistemas de animação, física, movimentação, clinch, ground game, renderização e inteligência artificial. Identifique as causas reais dos problemas.
2. **Priorização.** Organize os problemas por gravidade, impacto visual, impacto na jogabilidade e dependências técnicas.
3. **Implementação.** Corrija os sistemas fundamentais antes de adicionar novas funcionalidades. Não crie sistemas paralelos desnecessários. Reaproveite e evolua a arquitetura existente sempre que tecnicamente adequado.
4. **Integração.** Garanta que todas as melhorias estejam efetivamente integradas ao jogo principal.
5. **Testes.** Execute testes reais, registre problemas encontrados e corrija as regressões.
6. **Entrega.** Entregue uma versão funcional, integrada e testada.

Diretrizes inegociáveis:

- Não simule correções que não foram implementadas.
- Não esconda problemas com animações improvisadas.
- Não substitua sistemas funcionais sem necessidade.
- Não deixe funcionalidades desconectadas da gameplay.
- Não crie animações genéricas para todas as situações.
- Não aceite braços, pernas ou articulações deformados.
- Não aceite personagens patinando pelo cenário.
- Não aceite contato físico sem coerência.
- Não aceite transições instantâneas ou teletransportes.
- Não encerre o trabalho apenas apresentando um relatório.

**PRIORIDADE ABSOLUTA: NATURALIDADE, BIOMECÂNICA, CONTATO FÍSICO E JOGABILIDADE.**

O resultado precisa transmitir a sensação de estar controlando atletas reais dentro de um octógono, com movimentação fluida, golpes convincentes, luta agarrada profunda e respostas físicas coerentes. Use UFC Undisputed 3 como referência de profundidade, variedade e qualidade de gameplay, mas procure superar suas limitações técnicas com sistemas modernos.

Não quero apenas um Cage Pulse com gráficos melhores. Quero um Cage Pulse com um sistema de combate muito melhor.

## Pedidos que chegaram depois (31/12/2026)

- "Corrigir também pés de curupira e melhorar de forma SUBSTANCIAl o impacto e contato dos golpes com o outro atleta e
  capriche imensamente nos melhores momentos pra ser nivel transmissão de UFC mesmo" (14h18)
- "e também melhore muito a defesa de queda e a guarda pra socos, chutes no corpo, pernas e panturrilhas e tbm no caso de
  pernas a possibilidade de machucar o rival com a defesa" (14h19)
