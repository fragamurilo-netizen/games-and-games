# Personagens V3 — auditoria da V2

Data de referência: 03/12/2026. Os nomes 2.0, 2.1 e 2.2 designam ensaios internos da geração V2. Este diagnóstico foi registrado antes da reconstrução V3. As imagens preservadas em `docs/visual/v2/` documentam a base; os artefatos completos dos ensaios permanecem em `build/`.

## Diagnóstico central

A V2 é uma composição de desenhos diferentes que compartilham números, mas não a mesma anatomia geométrica. O retrato é um relevo frontal sobre malhas 2D; a pesagem é um conjunto de faixas que esticam uma superfície corporal pré-iluminada; a luta usa outro contorno de cabeça e perfis tabelados de membros. A ampliação dos parâmetros aumenta a variedade das bordas, mas não reconstrói de maneira suficiente as estruturas internas. Mudanças de proporção podem esticar a iluminação, deslocar peças ou fazer duas superfícies se cruzarem.

A V3 precisa substituir essa separação por uma superfície humana espacial própria de cada identidade, com pontos anatômicos, regiões de tecido e esqueleto compartilhados. Retrato e corpo devem resultar de câmeras sobre a mesma geometria. A base topológica pode ser reutilizada; a forma final precisa resultar de deformações locais de osso, músculo e gordura, e não de escalas globais ou seleção entre poucas imagens de definição.

## Mapa da implementação e limitações

| Área | V2 inspecionada | Limitação estrutural |
| --- | --- | --- |
| Identidade | `Fighter.face_seed`, `eth`, `look`, `look0`; `FaceGen.features`; ensaio `VisualIdentity` com 28 eixos | Os eixos são consumidos de formas diferentes por três desenhadores. Não existe malha humana canônica nem sistema único de marcos anatômicos. |
| Crânio e face | `PortraitView._head_contour`, `_hw`, `_skull_pt`; contorno radial e camadas de olhos, nariz, boca e orelhas | Não há superfície fechada com órbitas, pálpebras, nariz e lábios conectados. A projeção 2D simula profundidade com deslocamentos locais. |
| Luz facial | `FaceShade._run`, `_relief`, `_anatomy`; seis campos cranianos 73×89, mesclados e registrados sobre traços | Iluminação aproximada sobre um campo frontal. A mescla e o registro não equivalem a deformar uma cabeça espacial; normais e oclusão podem marcar sulcos inexistentes. |
| Proporções faciais | `FaceGen._apply_shape`, `_individuality`, `_proportion_floor`, `_apply_female`, `_fem_finish`, `_apply_glam` | Ajustes sucessivos competem. Vários limites e correções de beleza removem variação previamente sorteada; o feminino tende a olhos abertos, mandíbula suave e maquiagem. O ensaio 2.2 ampliou os limites, mas conserva a composição original. |
| Pele | Cores, ruído, poros, manchas e luz em camadas de `PortraitView`; atlas neutros de anatomia | Parte do detalhe é independente da curvatura e pode parecer pintada. Não há material de pele avaliado sobre a geometria final com iluminação consistente em todos os ângulos. |
| Corpo inteiro | `BodyView._torso`, `_limb`, `_skin_strip`; atlas `body.png` 896×1920 | Atlas com sete vistas/segmentos e dez linhas, correspondentes a dois sexos e cinco definições. A malha da pesagem deforma a silhueta; a anatomia interna ainda deriva de poucas superfícies. |
| Peso e altura | `FighterGenerator.HEIGHT`, `natural_kg`, `height_cm`, `reach_cm`; `wt`, `ms`, `bf`, `tr`; índice de massa no ensaio 2.2 | Não existe conservação de volume/composição. Peso não é convertido em volumes regionais que somam uma massa coerente. Proporções masculinas e femininas contêm fórmulas rígidas. |
| Musculatura | Atlas de definição; larguras de membros; relevo adicional de peitoral e abdômen no ensaio 2.2 | Peitoral, deltoides, dorsais, glúteos, quadríceps e panturrilhas não são tecidos individuais sobre o mesmo esqueleto. |
| Gordura | `body_fat`, `belly`, largura da cintura, bochechas, transparências suavizadoras | Alteração concentrada em cintura/rosto e redução de definição. Falta distribuição tridimensional diferenciada em membros, quadril, peito e costas. |
| Cabelo | `STYLE_P`, `_build_cap`, `_front_piece`, `_back_hair`, fibras de calota; `HairShape.of` para a luta | Catálogo amplo, mas baseado em calotas, painéis e formas auxiliares. O palco resume cortes pelos nomes; não compartilha raízes, direção de crescimento ou mechas espaciais com o retrato. |
| Barba | Máscaras 2D de densidade e fios sobre a malha; outra silhueta em `Rig2D._prep_head_shapes` | Contorno acompanha a mandíbula apenas no plano de cada desenhador. Não há folículos sobre a superfície real do rosto. Cruzamentos entre contornos podem invalidar a triangulação. |
| Luta | `Rig2D`, `SubScenes`, `FightStage2D`; caminho 3D existente em `Body3D`/`FightView3D` | Comprimentos e poses já são reutilizáveis. A anatomia visível continua em tabelas de perfis, separada do retrato e da pesagem. |
| Retratos e cache | `Portraits`, workers, SubViewport, WebP; três resoluções; 80 MiB em memória; até 4.000 arquivos | A infraestrutura de fila e cache é útil. Construir milhares de comandos de desenho por cabeça é caro; um novo renderer deve preservar a fila, o cache e o cancelamento. |
| Similaridade | Ensaio `VisualIdentity.assign`, assinatura de 11 medidas faciais, buckets e até oito tentativas | Não mede silhueta. Distância numérica não prova diferença visual; deve haver teste com roupa, cabelo, iluminação e câmera padronizados. |
| Envelhecimento | `_apply_aging`, sorteios de penteado por fase; `Development.yearly_look` e adaptação semanal do ensaio | O rosto recebe marcas; o esqueleto e a distribuição de tecidos não evoluem juntos. Penteados por idade podem mudar de forma descontínua. O mesmo osso adulto deve permanecer reconhecível. |
| Persistência | `Fighter.to_dict/from_dict`, `GameWorld.to_dict/from_dict`, versão do cache de retratos | A semente isolada não protege contra mudanças futuras do algoritmo. A migração V3 precisa materializar uma descrição versionada, preservar os parâmetros escolhidos e evitar nova aleatorização ao carregar. |
| Editor | `look_screen.gd`, prévias assíncronas e ajustes em `look`; Original em `look0` | A interface já oferece muitos parâmetros, mas eles atuam em desenhadores separados. O editor V3 precisa controlar a identidade espacial comum e mostrar também a ficha física. |

## Evidências obtidas na base

- A rotação artificial de 9–19 graus produziu o rosto torto apontado pelo dono. O último ensaio reduz esse efeito, mas conserva o princípio de projetar peças frontais sobre um relevo.
- Há diversidade de cabelo e de cor no catálogo, porém a grade de 60 evidencia repetição de organização facial, pescoço, peito, cintura e pernas.
- O último ensaio gera mil assinaturas faciais distintas e preserva os valores após JSON. Isso comprova determinismo e diversidade numérica; não basta para comprovar mil indivíduos visualmente distintos.
- A varredura da luta cobre 19.690 quadros e a carreira avança 52 semanas nos dois modos. Esses testes devem acompanhar a reconstrução para preservar simulação, contatos e salvamentos.
- Os dados de referência MakeHuman HM08 em CC0 já utilizados no projeto incluem topologia, grupos anatômicos, pesos e alvos de morfologia. Atualmente apenas campos de profundidade e superfícies pré-iluminadas chegam ao jogo. A V3 deve avaliar a geometria e os alvos diretamente, com deformação regional e normais recalculadas.

## Arquitetura definida para a reconstrução

1. Uma identidade V3 versionada contém estrutura óssea adulta estável, traços faciais, parâmetros de tecidos, pigmentação e folículos. Medidas físicas e estado de carreira entram como variáveis de estado; o RNG da carreira não participa da aparência.
2. Migração idempotente materializa a identidade a partir da semente e dos traços V2 existentes. Preserva pele, olhos, cabelo, barba, medidas, sinais e edições manuais. Saves já migrados conservam os dados materializados.
3. Um construtor de geometria gera a superfície final e os marcos anatômicos a partir de deformações locais. Não deve esticar fotografias nem gerar imagens de elenco por IA. A identidade espacial deve alimentar retrato, corpo, perfil e representação de combate.
4. O material de pele e os pelos são avaliados sobre essa superfície. Cabelos e barbas têm raízes, mechas, comprimento, direção e densidade. Roupas esportivas cobrem corretamente a anatomia em todas as câmeras.
5. Renderização em níveis de detalhe, cache limitado e fila de trabalho mantêm as telas leves. Não se deve instanciar o elenco inteiro em 3D para mostrar uma lista.
6. O editor controla a mesma descrição e mostra retrato, corpo e medidas. A ficha física reúne altura, peso habitual, envergadura, categoria e composição.
7. Similaridade facial e corporal são avaliadas separadamente. A bateria inclui 100 atletas e 40 indivíduos padronizados, comparação com V2, envelhecimento do mesmo indivíduo, persistência e casos extremos de proporções.

## Critérios de saída

A auditoria está concluída para iniciar a reconstrução. A V3 ainda não está implementada nesta etapa. A entrega depende de geometria nova em uso no jogo, integração, migração, testes e inspeção das duas galerias. Compilação, contagem de parâmetros ou número de personagens isoladamente não encerram a validação. Desempenho em celular físico continua exigindo teste no aparelho; resultados do computador serão identificados como tal.

## Direção vigente — retorno à V2 (03/12/2026)

O dono suspendeu a reconstrução V3 e pediu aprimorar diretamente a V2. Os experimentos 3D e vetorial foram retirados da implementação ativa. Este documento conserva a auditoria e a proposta histórica, sem representar o plano atual.

A entrega pública passa a **1.15.0**, conforme pedido explícito mais recente. Os nomes 2.0/2.1/2.2 registram ensaios internos da V2; não há migração para identidade V3 nem etapa de aprovação de protótipo. O objetivo atual é corrigir cabelo translúcido, apresentação feminina padronizada, anatomia, equipamento e luz na biblioteca existente, com os mesmos 20 atletas no antes/depois.
