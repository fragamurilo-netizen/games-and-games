# Água, areia e neve no PODIUM 2.5

## Piscinas

Cada estilo tem um ciclo de tração e recuperação ligado à pose. Jogador e rivais aceleram pelo mesmo cálculo de impulso e arrasto quadrático. A velocidade de saída da parede se dissipa gradualmente. A respiração alterna de lado conforme a fase do crawl. A ondulação submersa desloca água à frente do corpo e deixa uma esteira atrás dos pés. A profundidade dispersa o impulso e limita a espuma à superfície. Sem computação na GPU, a esteira usa o sistema de ondas analíticas.

A refração rejeita amostras acima da lâmina. O filtro da ondulação fina varia com o tamanho projetado do pixel. A espuma e as bolhas são efeitos visuais, sem impacto no resultado da prova.

## Areia e neve

A areia se acumula à frente do apoio em movimento. A borda recebe uma fração do material escavado. O contato consulta a altura deformada, com o mesmo amortecimento nas margens usado pelo material. A umidade altera a resposta à luz e à compactação.

No esqui e snowboard, a pista preparada e a neve solta vêm do mesmo corredor calculado entre portas. A neve solta aumenta o arrasto e reduz a aderência. A curvatura vertical modifica a carga nas pernas. A postura, os sulcos e a projeção de neve acompanham esses esforços.

## Referências de movimento

No crawl, os tornozelos agora acompanham a pernada com uma pequena defasagem. A referência para a alternância e a mobilidade dos pés é o [guia com vídeo da Swim England](https://www.swimming.org/justswim/tips-for-getting-front-crawl-right/).

No surfe, a pélvis fica apoiada durante a remada e as mãos passam por fora dos bordos. Na subida, o surfista apoia as palmas, recolhe as pernas e abre os braços para se equilibrar. A [demonstração introdutória da Surfing England](https://www.surfingengland.org/go-surf/how-to-guides/pop-up/) orientou a distinção entre remada e postura de pé. A transição direta para os pés é uma adaptação para o jogo. O controle da onda continua disponível durante a subida.

No esqui, os tornozelos e joelhos começam a trocar as bordas antes da inclinação do quadril. O esqui externo assume o apoio, conforme o [exercício de curvas paralelas da U.S. Ski & Snowboard](https://my.usskiandsnowboard.org/sites/default/files/documents/athletics/education/2012-13/documents/Carved.pdf). As solas acompanham a orientação das fixações no esqui e no snowboard.

Esses ajustes usam os textos técnicos disponíveis. Ângulos e tempos são parâmetros de animação do PODIUM. Não houve extração de poses dos vídeos nem mudança na pontuação ou nas trajetórias físicas.

## Validação

Execute `bash tools/run.sh superficies25_test`, `bash tools/run.sh sand_rope_test` e `bash tools/run.sh winter_test`. O primeiro mede a distância percorrida em oito segundos a 30, 60 e 120 Hz, com tolerância de um centímetro. Ele também compara o efeito da profundidade, a inversão da esteira, o arrasto fora do corredor e o volume de areia deslocado.

Para a conferência visual em Vulkan, observe a saída e a virada em `200medley`, a frenagem em `praia_m` e os sulcos de `ski_super_g_m` e `snow_f`. Os testes sem janela cobrem lógica e parâmetros. A aparência dos materiais requer renderização.

O teste `superficies25_test` verifica ainda a alternância dos tornozelos, a troca de borda e a perda de aderência. Ele resolve a cinemática inversa em corpos de 1,62 m e 1,89 m para conferir a direção das solas e a passagem para a postura de pé em quatro fases distintas da remada. Ao revisar `surfe_m` e `surfe_f`, confira a posição das palmas no convés ao levantar e a ausência de uma nova subida ao voltar de um aéreo.
