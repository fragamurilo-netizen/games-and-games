# Ensaio de estúdio

As oito pranchas transparentes deste diretório são arte original produzida com o gerador de imagens da OpenAI para Cage Pulse. Elas representam atletas fictícios adultos de MMA em roupa de competição. Os arquivos não contêm retratos pessoais nem fotografias dos atletas do jogo.

Cada prancha tem 1.254 × 1.254 pixels, com quatro recortes de 627 × 627. Na linha de cima ficam os homens, na de baixo as mulheres com top esportivo. Na primeira coluna fica a postura de meio corpo e na segunda a pose com cinturão. O enquadramento de rosto reaproveita a primeira coluna para manter os mesmos ombros e clavículas. A prancha `athletic.png` é compartilhada com a composição das miniaturas de rosto.

| Arquivo | Postura de meio corpo |
| --- | --- |
| `lean.png` | Guarda com punhos elevados |
| `athletic.png` | Braços nas laterais |
| `compact.png` | Luvas encostadas à frente do abdômen |
| `power.png` | Braços cruzados |
| `lean_alt.png` | Guarda alta, ombros mais largos e sardas |
| `athletic_alt.png` | Braços nas laterais e tronco esguio |
| `power_alt.png` | Braços cruzados e maior volume no abdômen |
| `compact_alt.png` | Luvas juntas e camiseta de compressão |

`scripts/ui/components/studio_pose.gd` usa o avatar da ficha ou do rascunho do editor e a mesma textura de rosto em todos os ângulos. Desde a 3.50.0 as pranchas servem só à cabeça do estúdio (Realista): quando a cabeça é desenhada (preferência 2D ou visual personalizado), as três poses usam o corpo desenhado do jogo (`BodyView`) recortado no peito, no calção ou na coxa, com o cinturão na cintura. A estatura, a massa, as proporções, as cores do uniforme e uma semente própria determinam o enquadramento e a composição. Em `studio_pose.gdshader` os ajustes do corpo são regionais. O rosto só recebe escala uniforme, rotação e iluminação. Os recortes corporais podem se repetir.

Desde a 3.52.0 a ficha usa o busto do retrato e abre o ensaio por “3 poses” no grupo de ações. Se faltar a foto de um lutador real, a silhueta preta substitui o retrato e o ensaio fica indisponível. As referências de enquadramento e iluminação foram usadas apenas para ajustar a câmera e a luz do jogo.

### Variações visuais

* Desde a 3.51.0, quatro medidas têm seis níveis independentes cada. A largura dos ombros, a cintura, o comprimento do tronco e a espessura dos braços oferecem 1.296 combinações para um mesmo peso e tom de pele. Cada atleta usa uma delas nas três poses. Os ajustes são relativos ao porte e podem ser sutis entre níveis vizinhos. As quatro bases alternativas foram geradas a partir das quatro originais e têm referências de pescoço e cor próprias.
* O peso habitual, a altura e as proporções salvas definem o porte. A diferença entre envergadura e estatura altera a posição de cotovelos e punhos. A forma do braço varia em torno do próprio eixo. A inclinação da pelve, altura das costelas, distribuição de volume e flexão dos cotovelos também respondem ao genoma. Cada atleta tem um ajuste de altura e distância das luvas. Os campos de composição do editor modulam tórax, cintura, quadril, antebraços e trapézio.
* Força e potência modulam discretamente o volume muscular aparente. Definição e gordura alteram relevo e sombras locais. As luvas e a placa usam áreas rígidas, enquanto o couro acompanha a cintura. A orientação leva em conta a guarda e permanece estável nas três fotos.
* A composição do rosto usa o genoma, a forma das maçãs, o volume dos músculos da mandíbula, idade, sardas e pintas. A linha do cabelo e a cor dos fios acompanham a idade atual. O envelhecimento altera a superfície sem sortear outros olhos ou outro crânio. As calotas de cabeça raspada se estendem até as têmporas. Tranças de boxeadora e box braids usam pontos separados para a raiz na cabeça, o início do feixe atrás de cada orelha e a queda sobre o ombro. Os recortes vêm das mesmas pranchas femininas do estúdio. A cor, o comprimento e os fios de contraste vêm do penteado na ficha. As pontas ficam atrás da luva elevada e do cinturão. Os recortes de cabelo do desenho têm tratamento próprio.
* Essas relações são escolhas visuais do jogo, sem valor de avaliação física. O estúdio projeta as tatuagens da ficha sobre as áreas de pele visíveis em cada pose. Os detalhes de cabelo, barba, tinta e uniforme são aproximações e podem diferir do desenho na luta.

O cinturão é um acessório do ensaio. A tela da ficha só o usa no cartaz de um campeão vigente. O ensaio não altera títulos, atributos, fotos armazenadas ou a aleatoriedade da carreira.

**Salvar PNG** renderiza a pose atual em 1.080 × 1.350 com o fundo de estúdio, sem a interface. A imagem só é gravada no local escolhido, com um seletor de arquivo do sistema onde houver suporte ou o seletor do Godot. Não há envio pela rede. O mesmo vale para a prévia de uma edição ainda sem salvar.

## Verificação

Executar no diretório do projeto com Godot 4.7.2. A primeira chamada valida as oito pranchas e a separação entre avatar e foto em ambos os estilos, sem abrir a janela. As duas seguintes conferem os bustos e a ficha. As duas últimas geram galerias comparáveis de todas as categorias de MMA em ambos os estilos, exercitam a ficha e o editor e verificam a gravação e releitura dos PNGs pixel a pixel. A opção `--anatomy` gera `proporcoes.png`, uma prova controlada com duas identidades e quatro configurações por pessoa. A mesma chamada produz `cortes.png`, com 12 combinações de cortes e tons de pele. Com `--cohort`, a verificação usa os três atletas da divisão M77 da safra 1478, de 2D e de estúdio, e grava `coorte.png`. Com `--braids`, a divisão F57 da mesma safra verifica o penteado e gera `trancas.png`. Para gerar a galeria alternativa de extremos de pigmentação e estatura, omitir a opção `--divisions`. A interação manual com o seletor do sistema fica fora do teste automatizado.

```sh
godot --headless -s res://tools/design_shots.gd -- --runner=studio_pose_runner
godot --audio-driver Dummy -s res://tools/design_shots.gd -- --runner=headshots_runner --out=/tmp/retratos
godot --audio-driver Dummy --resolution 390x844 -s res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/ficha --profile --png
godot --audio-driver Dummy --resolution 390x844 -s res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/poses-telefone --divisions --anatomy --editor --png
godot --audio-driver Dummy --resolution 1280x720 -s res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/poses-pc --divisions --anatomy --editor --png --pc
```

### Catálogo dos corpos

O comando abaixo renderiza o corpo sem a cabeça nem o fundo. A opção `--full` grava 1.296 pranchas WebP de 640 × 640 px e um índice CSV. Cada arquivo traz uma combinação das quatro medidas em duas linhas (masculina e feminina) e duas colunas (sem cinturão e com cinturão). A amostra alterna seis portes e seis tons de pele. Para manter os dois fixos, acrescente por exemplo `--peso=3 --pele=4`. Ambos vão de 1 a 6. Sem `--full`, o comando gera somente duas prévias. Em modo `--headless`, verifica as oito texturas e a quantidade de combinações de medidas, sem gravar imagens.

```sh
godot --audio-driver Dummy -s res://tools/design_shots.gd -- --runner=body_catalog_runner --out=/tmp/corpos --full
```

### Diversidade facial

A anatomia no estúdio deriva da identidade visual de cada atleta. Inclinação dos olhos, distância entre eles, arco das sobrancelhas, abertura das pálpebras, largura e ponta do nariz, espessura de cada lábio, queixo, maxilar e têmporas têm variações independentes com limites locais. Há pequenas assimetrias e diferenças de relevo. A forma dos ossos não muda ao envelhecer. Os ajustes de anatomia não consultam a nacionalidade.

```sh
godot --audio-driver Dummy -s res://tools/design_shots.gd -- --runner=studio_identity_runner --out=/tmp/geometria --mobile --all
godot --audio-driver Dummy -s res://tools/design_shots.gd -- --runner=studio_portrait_runner --out=/tmp/lote --pesos --lote
godot --audio-driver Dummy -s res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/novos --atlas
```

O primeiro teste mantém as referências dos olhos, nariz, boca e contorno, penteado, pigmentos e luz iguais dentro de cada grupo. Ele renderiza 64 homens e 64 mulheres em duas grades. A imagem `geometria.png` mostra os primeiros oito de cada grupo. A imagem `variedade.png` mostra 32 exemplos sem esses controles.

Para medir diferenças, o teste reduz o recorte central de 60 × 68 para 24 × 27 em cinza. Ele remove a média e normaliza cada vetor antes de medir a distância euclidiana para todos os outros rostos do grupo. A mediana das distâncias ao vizinho mais próximo e o par mais próximo ajudam a identificar regressões. Essas medidas descrevem apenas os pixels da amostra e não garantem que duas pessoas jamais vão se parecer. O segundo teste exercita o fluxo normal de geração em lote.

A opção `--all` repete a medição controlada com um rosto de referência de cada prancha de cada sexo. A sonda também verifica os sete canais de textura, e compara o resultado da leitura de todas as pranchas com o da leitura apenas das peças necessárias para cada retrato.

A opção `--mobile` aplica o limite de 48 MiB do cache de texturas ao processo de teste. Cada pedido mantém as pranchas para o contorno, os olhos, o nariz, a boca, o cabelo e, quando necessário, as tranças. A textura de clavículas é compartilhada. Durante a renderização em lote, o cache móvel retém até seis pranchas de rosto. Ao parar a rolagem, com a fila vazia e depois de pelo menos 1,5 segundo, ficam as três mais recentes. A sonda confere a ordem de descarte, a recarga e o limite calculado de bytes. Ela pode ser executada em PC e não mede o consumo físico de um aparelho Android.

A opção `--atlas` seleciona em uma carreira de teste o primeiro atleta gerado para cada contorno. Para as pranchas adicionadas depois das duas iniciais, o teste grava arquivos numerados por prancha e sexo, como `atlas3-m.png` e `atlas3-f.png`. Cada imagem mostra os nove atletas nas três poses com as características atribuídas pela carreira.
